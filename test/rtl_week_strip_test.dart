import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:material_ui/material_ui.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/core/theme.dart';
import 'package:vocabnotebook/data/spec.dart';
import 'package:vocabnotebook/data/store.dart';
import 'package:vocabnotebook/ui/plan_page.dart';

/// The plan week is a horizontal strip of seven day columns, opened on the day
/// the app is being used. In Arabic the layout is right to left, and the strip
/// used to open at the wrong end of the week: Saturday sat against the edge and
/// the earlier days were scrolled out of sight. A teacher opening the plan in
/// Arabic saw the end of the week first.
///
/// The check is on the pixels the strip occupies: the first day of the week has
/// to be inside the window, not just present in the widget tree.
void main() {
  String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  testWidgets('the Arabic week strip opens inside the week, not past its end',
      (tester) async {
    SharedPreferences.setMockInitialValues({'examples_seeded': true});
    final controller = await AppController.load();
    ExtraStoreSpec? plan;
    for (final s in controller.spec.extraStores) {
      if (s.screen == 'plan') plan = s;
    }
    if (plan == null) {
      // ignore: avoid_print
      print('no plan store in this app: nothing to check');
      return;
    }
    final store = plan;
    await controller.setLanguage('ar');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await controller.replaceExtra(store.id, [
      for (var i = 0; i < 5; i++)
        {
          'id': 'day-$i',
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          store.record.dateField:
              iso(today.add(Duration(days: i - 1))),
          store.record.titleField: 'LESSON $i',
        },
    ]);

    // A phone-width window, so the strip has to scroll: at a wide window every
    // column fits and the defect cannot show.
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(controller.spec, Brightness.light, arabic: true),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const PlanPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // The week starts on Sunday in this engine, so Sunday is the column that
    // has to be on the screen when the plan opens.
    final first = find.text('الأحد');
    expect(first, findsWidgets, reason: 'the first day of the week is on the plan');
    final rect = tester.getRect(first.first);
    expect(rect.left, greaterThanOrEqualTo(0.0),
        reason: 'the first day is clipped off the leading edge');
    expect(rect.right, lessThanOrEqualTo(420.0),
        reason: 'the first day is clipped off the trailing edge');
  });
}
