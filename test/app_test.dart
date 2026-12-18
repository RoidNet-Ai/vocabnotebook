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
    expect(l.t('recordsCount', {'n': '7'}), contains('7'));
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
}
