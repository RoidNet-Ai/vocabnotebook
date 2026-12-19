import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/core/theme.dart';
import 'package:vocabnotebook/data/store.dart';
import 'package:vocabnotebook/ui/record_editor.dart';

/// The editor counts its steps in one line: "Step 1 of 2". The Arabic line used
/// to mix numeral systems, a Western step number beside a hardcoded Arabic-Indic
/// total, so a reader saw one system for the step and another for the total.
///
/// The check is on the characters that reach the screen, not on the code: every
/// digit in that line has to belong to the same numeral system.
void main() {
  bool arabicIndic(int r) => r >= 0x0660 && r <= 0x0669;
  bool western(int r) => r >= 0x30 && r <= 0x39;

  for (final locale in ['ar', 'en']) {
    testWidgets('the step counter uses one numeral system ($locale)',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': locale,
        'examples_seeded': true,
      });
      final c = await AppController.load();
      await tester.pumpWidget(AppScope(
        controller: c,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(c.spec, Brightness.light, arabic: c.arabic),
          locale: Locale(locale),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const RecordEditorPage(),
        ),
      ));
      await tester.pump();

      final line = locale == 'ar' ? 'الخطوة' : 'Step ';
      final found = tester.widgetList<Text>(find.byType(Text)).where((t) {
        final data = t.data;
        return data != null && data.contains(line);
      }).toList();
      expect(found, isNotEmpty, reason: 'the step counter is on the editor');

      final digits = <int>[];
      for (final t in found) {
        for (final r in t.data!.runes) {
          if (arabicIndic(r) || western(r)) digits.add(r);
        }
      }
      expect(digits.length, greaterThanOrEqualTo(2),
          reason: 'the counter carries a step and a total');
      final allArabicIndic = digits.every(arabicIndic);
      final allWestern = digits.every(western);
      expect(allArabicIndic || allWestern, isTrue,
          reason: 'the step counter mixes numeral systems: '
              '${found.map((t) => t.data).join(' / ')}');
    });
  }
}
