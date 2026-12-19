import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:material_ui/material_ui.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/core/theme.dart';
import 'package:vocabnotebook/data/spec.dart';
import 'package:vocabnotebook/data/store.dart';
import 'package:vocabnotebook/ui/plan_page.dart';

/// The plan screen says "Lessons this week" over a list. This is the check that
/// the list is that week: a lesson from last week under that heading is a claim
/// the screen does not keep, and it was the defect the store captures found.
///
/// The file runs in every app built from the engine. An app with no plan store
/// has no such screen, so the test says so and passes.
void main() {
  String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  testWidgets('the plan list is this week, not the whole store', (tester) async {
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
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateField = store.record.dateField;
    final titleField = store.record.titleField;

    await controller.replaceExtra(store.id, [
      {
        'id': 'this-week',
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        dateField: iso(today),
        titleField: 'THIS WEEK LESSON',
      },
      {
        'id': 'last-week',
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        dateField: iso(today.subtract(const Duration(days: 10))),
        titleField: 'LAST WEEK LESSON',
      },
    ]);

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(controller.spec, Brightness.light),
          home: const PlanPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('THIS WEEK LESSON'), findsWidgets,
        reason: 'this week\'s lesson must be on the screen');
    expect(find.textContaining('LAST WEEK LESSON'), findsNothing,
        reason: 'a lesson from ten days ago is not this week');
  });
}
