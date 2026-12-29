import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sutro/core/l10n.dart';
import 'package:sutro/core/strings_bn.dart';
import 'package:sutro/data/sample/sample_seed.dart';

void main() {
  test('every text in the app has a Bangla translation', () {
    final direct = RegExp(r"""(['"])((?:(?!\1)[^\\$\n]|\\.)+)\1\s*\.trf?\b""");
    final choice = RegExp(r"""[?:]\s*(['"])((?:(?!\1)[^\\$\n])+)\1\s*(?:\)\.trf?\b|:[^;\n]{0,160}?\)\.trf?\b)""");
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      for (final m in [...direct.allMatches(s), ...choice.allMatches(s)]) {
        final k = m[2]!.replaceAll(r"\'", "'");
        if (!stringsBn.containsKey(k)) missing.add('$k  (${f.path})');
      }
    }
    expect(missing, isEmpty);
  });

  test('pick lists have a Bangla translation', () {
    for (final k in ['institutes', 'technologies', 'positions', 'districts']) {
      for (final v in sampleMeta[k]!) {
        expect(stringsBn.containsKey(v), isTrue, reason: '$k: $v');
      }
    }
  });

  test('translations keep the same {0} places', () {
    final slot = RegExp(r'\{\d\}');
    stringsBn.forEach((en, bn) {
      expect(slot.allMatches(bn).map((m) => m[0]).toSet(), slot.allMatches(en).map((m) => m[0]).toSet(), reason: en);
    });
  });

  test('numbers, times and sizes read well in both languages', () {
    addTearDown(() => Lang.code.value = 'en');
    expect(num_(1240), '1,240');
    expect([for (var i = 1; i < 5; i++) ordinal(i)], ['1st', '2nd', '3rd', '4th']);
    expect(duration(760), '12:40');
    expect(fileSize(1024 * 1024 * 1024), '1.0 GB');
    expect(ago(DateTime.now().subtract(const Duration(hours: 2))), '2 hours ago');
    expect(ago(DateTime.now().subtract(const Duration(minutes: 1))), '1 minute ago');
    Lang.code.value = 'bn';
    expect(num_(1240), '১,২৪০');
    expect(ordinal(5), '৫ম');
    expect(ago(DateTime.now().subtract(const Duration(hours: 2))), '২ ঘণ্টা আগে');
  });
}
