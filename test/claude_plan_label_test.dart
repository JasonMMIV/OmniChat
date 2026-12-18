// Claude plan labels (P2-2B): organisation type mapping, legacy claim
// normalisation, Team seat multiplier and the fail-open profile lookup.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/services/auth/claude_oauth_adapter.dart';

ProviderOAuthCredentials _credentials({
  String? planType,
  Map<String, dynamic> extra = const <String, dynamic>{},
}) => ProviderOAuthCredentials(
  accessToken: 'access-token',
  refreshToken: 'refresh-token',
  expiresAt: DateTime.now().add(const Duration(hours: 1)),
  sessionId: 'session-1',
  accountId: 'account-1',
  email: 'user@example.com',
  planType: planType,
  extra: extra,
);

http.Response _json(Map<String, dynamic> body, {int status = 200}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: const <String, String>{'content-type': 'application/json'},
    );

http.Client _usageClient({
  required Map<String, dynamic> usage,
  Map<String, dynamic>? profile,
  int profileStatus = 200,
  bool profileThrows = false,
  void Function(Uri uri)? onRequest,
}) {
  return MockClient((request) async {
    onRequest?.call(request.url);
    if (request.url.path.endsWith('/api/oauth/usage')) {
      return _json(usage);
    }
    if (request.url.path.endsWith('/api/oauth/profile')) {
      if (profileThrows) throw http.ClientException('offline');
      return _json(profile ?? const <String, dynamic>{}, status: profileStatus);
    }
    return _json(const <String, dynamic>{}, status: 404);
  });
}

void main() {
  group('formatClaudePlanLabel', () {
    test('maps organisation types', () {
      expect(formatClaudePlanLabel('claude_team'), 'Team');
      expect(formatClaudePlanLabel('claude_max'), 'Max');
      expect(formatClaudePlanLabel('claude_pro'), 'Pro');
      expect(formatClaudePlanLabel('claude_enterprise'), 'Enterprise');
    });

    test('normalises legacy lowercase values', () {
      expect(formatClaudePlanLabel('max'), 'Max');
      expect(formatClaudePlanLabel('plus'), 'Plus');
      expect(formatClaudePlanLabel('  pro  '), 'Pro');
    });

    test('unknown values keep their text with a capital first letter', () {
      expect(formatClaudePlanLabel('custom_tier'), 'Custom_tier');
      expect(formatClaudePlanLabel('Team'), 'Team');
    });

    test('Team premium seats append the rate-limit multiplier', () {
      expect(
        formatClaudePlanLabel('claude_team', rateLimitTier: 'team_max_5x'),
        'Team 5x',
      );
      expect(
        formatClaudePlanLabel('Team', rateLimitTier: 'max_20x_default'),
        'Team 20x',
      );
    });

    test('the multiplier is Team-only and ignores other plans', () {
      expect(
        formatClaudePlanLabel('claude_max', rateLimitTier: 'team_max_5x'),
        'Max',
      );
      expect(formatClaudePlanLabel('claude_team'), 'Team');
      expect(formatClaudePlanLabel(null), isNull);
      expect(formatClaudePlanLabel('   '), isNull);
    });
  });

  group('parseClaudeUsage plan fields', () {
    test('reads plan_type and rate_limit_tier', () {
      final usage = parseClaudeUsage(<String, dynamic>{
        'plan_type': 'claude_team',
        'rate_limit_tier': 'team_max_5x',
        'five_hour': <String, dynamic>{'utilization': 10},
      }, fetchedAt: DateTime.utc(2026, 12, 1));
      expect(usage.planType, 'claude_team');
      expect(usage.rateLimitTier, 'team_max_5x');
    });

    test('falls back to organization.rate_limit_tier', () {
      final usage = parseClaudeUsage(<String, dynamic>{
        'organization': <String, dynamic>{'rate_limit_tier': 'max_20x'},
      }, fetchedAt: DateTime.utc(2026, 12, 1));
      expect(usage.rateLimitTier, 'max_20x');
    });
  });

  group('ClaudeOAuthAdapter.refresh', () {
    test('token refresh keeps provider extras', () async {
      final adapter = ClaudeOAuthAdapter();
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/v1/oauth/token')) {
          return _json(<String, dynamic>{
            'access_token': 'new-access',
            'refresh_token': 'new-refresh',
            'expires_in': 3600,
          });
        }
        return _json(const <String, dynamic>{}, status: 404);
      });

      final refreshed = await adapter.refresh(
        credentials: _credentials(
          planType: 'Team',
          extra: <String, dynamic>{'claudeRateLimitTier': 'team_max_5x'},
        ),
        client: client,
      );
      expect(refreshed.accessToken, 'new-access');
      expect(refreshed.planType, 'Team');
      expect(refreshed.extra['claudeRateLimitTier'], 'team_max_5x');
    });
  });

  group('ClaudeOAuthAdapter.fetchUsage profile lookup', () {
    test('cached login plan wins and skips the profile request', () async {
      Uri? profileHit;
      final adapter = ClaudeOAuthAdapter();
      final usage = await adapter.fetchUsage(
        credentials: _credentials(planType: 'Max'),
        client: _usageClient(
          usage: <String, dynamic>{
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          onRequest: (uri) {
            if (uri.path.endsWith('/api/oauth/profile')) profileHit = uri;
          },
        ),
      );
      expect(usage.planType, 'Max');
      expect(profileHit, isNull);
    });

    test('cached Team tier is reused without a profile call', () async {
      Uri? profileHit;
      final adapter = ClaudeOAuthAdapter();
      final usage = await adapter.fetchUsage(
        credentials: _credentials(
          planType: 'Team',
          extra: <String, dynamic>{'claudeRateLimitTier': 'team_max_5x'},
        ),
        client: _usageClient(
          usage: <String, dynamic>{
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          onRequest: (uri) {
            if (uri.path.endsWith('/api/oauth/profile')) profileHit = uri;
          },
        ),
      );
      expect(usage.rateLimitTier, 'team_max_5x');
      expect(usage.planType, 'Team');
      expect(profileHit, isNull);
    });

    test('cached Team without a tier asks the profile once', () async {
      final adapter = ClaudeOAuthAdapter();
      final usage = await adapter.fetchUsage(
        credentials: _credentials(planType: 'Team'),
        client: _usageClient(
          usage: <String, dynamic>{
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          profile: <String, dynamic>{
            'organization': <String, dynamic>{
              'organization_type': 'claude_team',
              'rate_limit_tier': 'team_max_5x',
            },
          },
        ),
      );
      expect(usage.planType, 'Team');
      expect(usage.rateLimitTier, 'team_max_5x');
    });

    test('profile supplies Team + 5x seat label', () async {
      final adapter = ClaudeOAuthAdapter();
      final usage = await adapter.fetchUsage(
        credentials: _credentials(),
        client: _usageClient(
          usage: <String, dynamic>{
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          profile: <String, dynamic>{
            'organization': <String, dynamic>{
              'organization_type': 'claude_team',
              'rate_limit_tier': 'team_max_5x',
            },
          },
        ),
      );
      expect(usage.planType, 'Team');
      expect(
        formatClaudePlanLabel(
          usage.planType,
          rateLimitTier: usage.rateLimitTier,
        ),
        'Team 5x',
      );
    });

    test('profile failure keeps the usage payload plan', () async {
      final adapter = ClaudeOAuthAdapter();
      for (final client in <http.Client>[
        _usageClient(
          usage: <String, dynamic>{
            'plan_type': 'max',
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          profileThrows: true,
        ),
        _usageClient(
          usage: <String, dynamic>{
            'plan_type': 'max',
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          profileStatus: 500,
        ),
      ]) {
        final usage = await adapter.fetchUsage(
          credentials: _credentials(),
          client: client,
        );
        expect(usage.planType, 'max');
        expect(usage.windows.single.percent, 12);
      }
    });

    test('unknown organisation type leaves the plan untouched', () async {
      final adapter = ClaudeOAuthAdapter();
      final usage = await adapter.fetchUsage(
        credentials: _credentials(),
        client: _usageClient(
          usage: <String, dynamic>{
            'five_hour': <String, dynamic>{'utilization': 12},
          },
          profile: <String, dynamic>{
            'organization': <String, dynamic>{
              'organization_type': 'claude_free',
            },
          },
        ),
      );
      expect(usage.planType, isNull);
    });
  });
}
