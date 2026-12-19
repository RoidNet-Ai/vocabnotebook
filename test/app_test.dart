import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/core/l10n.dart';
import 'package:vocabnotebook/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every English key has an Arabic line', () {
    final en = baseStrings['en']!;
    final ar = baseStrings['ar']!;
    for (final key in en.keys) {
      expect(ar.containsKey(key), isTrue, reason: 'missing Arabic for $key');
      expect(ar[key]!.trim().isEmpty, isFalse, reason: 'empty Arabic for $key');
    }
  });

  test('arabic-indic digits are rewritten', () {
    expect(latinDigits('\u0661\u0662\u0663'), '123');
  });

  test('strings interpolate arguments', () {
    final l = L('en', baseStrings['en']!);
    expect(l.tn('recordsCount', 7), contains('7'));
  });

  test('a counted noun takes the form its count asks for', () {
    final en = L('en', baseStrings['en']!);
    final ar = L('ar', baseStrings['ar']!);
    expect(en.tn('recordsCount', 1), '1 record');
    expect(en.tn('recordsCount', 7), '7 records');
    expect(ar.tn('recordsCount', 1), 'سجل واحد');
    expect(ar.tn('recordsCount', 2), 'سجلان');
    expect(ar.tn('recordsCount', 7), '7 سجلات');
    expect(ar.tn('recordsCount', 15), '15 سجلاً');
    expect(ar.tn('dueIn', 3), 'بعد 3 أيام');
    expect(ar.tn('dueIn', 12), 'بعد 12 يوماً');
    expect(ar.tn('itemsCount', 2), 'عنصران');
  });

  testWidgets('the app opens with its own spec and content', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppController.load();
    expect(controller.spec.id.isNotEmpty, isTrue);
    expect(controller.spec.fields.isNotEmpty, isTrue);
    expect(controller.content.chapters.isNotEmpty, isTrue);
    expect(controller.content.taskCount > 0, isTrue);
    await tester.pumpWidget(RoidApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Scaffold), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('term weight split counts each assignment once and splits partial terms', () {
    final records = <Map<String, dynamic>>[
      // One assignment, two students: the weight counts once, not twice.
      {'id': '1', 'assignment': 'Quiz 1', 'weight': 30, 'score': 90, 'graded': true},
      {'id': '2', 'assignment': 'Quiz 1', 'weight': 30, 'score': 80, 'graded': true},
      // Still to grade: its weight has to land on the remaining side.
      {'id': '3', 'assignment': 'Final', 'weight': 70, 'score': null, 'graded': false},
    ];
    final split = termWeightSplit(records);
    expect(split.decided, 30);
    expect(split.remaining, 70);
    expect(split.decided / (split.decided + split.remaining) * 100, 30);
  });
}
