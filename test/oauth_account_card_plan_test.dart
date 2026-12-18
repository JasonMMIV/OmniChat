// OAuth account card plan label (P2-2B): Team seat multipliers, legacy
// lowercase claims and unknown values.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/features/provider/widgets/oauth_account_card.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

ProviderOAuthCredentials _credentials({String? planType}) =>
    ProviderOAuthCredentials(
      accessToken: 'access',
      refreshToken: 'refresh',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
      sessionId: 'session',
      accountId: 'account',
      email: 'user@example.com',
      planType: planType,
    );

Future<void> _pump(
  WidgetTester tester, {
  required String? credentialPlan,
  String? usagePlan,
  String? rateLimitTier,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: OAuthAccountCard(
          provider: OAuthProvider.claude,
          credentials: _credentials(planType: credentialPlan),
          usage: OAuthUsage(
            windows: const <OAuthUsageWindow>[
              OAuthUsageWindow(kind: 'session', percent: 12),
            ],
            planType: usagePlan,
            rateLimitTier: rateLimitTier,
            fetchedAt: DateTime.now(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders Team 5x from the usage snapshot', (tester) async {
    await _pump(
      tester,
      credentialPlan: null,
      usagePlan: 'Team',
      rateLimitTier: 'team_max_5x',
    );
    expect(find.textContaining('Team 5x'), findsOneWidget);
  });

  testWidgets('normalises a legacy max claim', (tester) async {
    await _pump(tester, credentialPlan: 'max');
    expect(find.textContaining('Max'), findsOneWidget);
  });

  testWidgets('unknown values keep their text', (tester) async {
    await _pump(tester, credentialPlan: 'custom_tier');
    expect(find.textContaining('Custom_tier'), findsOneWidget);
  });

  testWidgets('no plan falls back to the account descriptor', (tester) async {
    await _pump(tester, credentialPlan: null);
    expect(find.textContaining('Claude'), findsOneWidget);
  });
}
