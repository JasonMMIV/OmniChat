import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';

Map<String, dynamic> _def(String name) => <String, dynamic>{
  'type': 'function',
  'function': <String, dynamic>{
    'name': name,
    'parameters': <String, dynamic>{},
  },
};

void main() {
  test('every built-in profile is opt-out by default', () {
    for (final profile in SubagentProfiles.builtIns) {
      expect(profile.imageGenerationEnabled, isFalse, reason: profile.id);
    }
  });

  test('a stored profile without the field loads as disabled', () {
    final profile = SubagentProfile.tryFromJson(<String, dynamic>{
      'id': 'myhelper',
      'name': 'My helper',
      'description': 'x',
    });
    expect(profile, isNotNull);
    expect(profile!.imageGenerationEnabled, isFalse);
  });

  test('the field round-trips and is omitted when false', () {
    const base = SubagentProfile(id: 'h', name: 'H', description: 'd');
    expect(base.toJson().containsKey('imageGenerationEnabled'), isFalse);
    final enabled = base.copyWith(imageGenerationEnabled: true);
    expect((enabled.toJson()['imageGenerationEnabled']) as bool, isTrue);
    expect(enabled.copyWith(description: 'e').imageGenerationEnabled, isTrue);
  });

  test('permits() blocks generate_image until the profile opts in', () {
    const base = SubagentProfile(id: 'h', name: 'H', description: 'd');
    expect(base.permits('generate_image'), isFalse);
    final enabled = base.copyWith(imageGenerationEnabled: true);
    expect(enabled.permits('generate_image'), isTrue);
  });

  test('a read-only profile can never use generate_image', () {
    const readOnly = SubagentProfile(
      id: 'h',
      name: 'H',
      description: 'd',
      readOnly: true,
      imageGenerationEnabled: true,
    );
    expect(readOnly.permits('generate_image'), isFalse);
  });

  test('stored read-only profiles drop the image opt-in on load', () {
    final profile = SubagentProfile.tryFromJson(<String, dynamic>{
      'id': 'h',
      'name': 'H',
      'description': 'd',
      'readOnly': true,
      'imageGenerationEnabled': true,
    });
    expect(profile!.imageGenerationEnabled, isFalse);
  });

  test('ad-hoc helpers never inherit generate_image', () {
    final child = subagentChildTools(<Map<String, dynamic>>[
      _def('file_read'),
      _def('generate_image'),
    ]);
    expect(
      child.map((d) => (d['function'] as Map)['name']),
      isNot(contains('generate_image')),
    );
  });

  test('an opted-in profile keeps generate_image in the child list', () {
    const profile = SubagentProfile(
      id: 'img',
      name: 'Image',
      description: 'd',
      imageGenerationEnabled: true,
    );
    final child = subagentChildTools(<Map<String, dynamic>>[
      _def('generate_image'),
    ], profile: profile);
    expect(
      child.map((d) => (d['function'] as Map)['name']),
      contains('generate_image'),
    );
  });
}
