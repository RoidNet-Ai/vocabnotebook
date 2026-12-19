import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/core/theme.dart';
import 'package:vocabnotebook/data/store.dart';
import 'package:vocabnotebook/ui/home_page.dart';
import 'package:vocabnotebook/ui/library_page.dart';

/// Content an app ships has to be reachable from a tab or a card.
///
/// An app in this family carried eleven chapters and eight calculators that no
/// screen opened: the pages existed, the data existed, and a reader could not
/// get to either. That is worse than thin content, because nothing on the screen
/// looks wrong. This test walks the route rather than trusting the page list: it
/// finds the entry on home, taps it, and checks the page it lands on.
void main() {
  testWidgets('home leads to the library the app ships', (tester) async {
    SharedPreferences.setMockInitialValues({'examples_seeded': true});
    final c = await AppController.load();
    if (c.content.chapters.isEmpty) {
      // ignore: avoid_print
      print('no content in this app: nothing to reach');
      return;
    }
    await tester.pumpWidget(AppScope(
      controller: c,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(c.spec, Brightness.light, arabic: c.arabic),
        locale: c.arabic ? const Locale('ar') : const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomePage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final entry = find.text(c.strings.t('tabLibrary'));
    expect(entry, findsWidgets,
        reason: 'the app ships ${c.content.chapters.length} chapters and home '
            'has no way in');
    await tester.tap(entry.first);
    // Bounded pumps rather than pumpAndSettle: a banner or a progress ring on
    // the page under test can animate forever, and a test that waits for quiet
    // would hang instead of reporting.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LibraryPage), findsOneWidget,
        reason: 'the entry on home does not open the library');
  });
}
