// ignore_for_file: unused_element, unused_import
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocabnotebook/app.dart';
import 'package:vocabnotebook/ui/signature.dart';
import 'package:vocabnotebook/core/theme.dart';
import 'package:vocabnotebook/data/store.dart';
import 'package:vocabnotebook/ui/settings_page.dart';
import 'package:vocabnotebook/ui/tools_page.dart';
import 'package:vocabnotebook/ui/record_editor.dart';

Future<void> _loadFonts() async {
  final en = FontLoader('Noto Sans')
    ..addFont(rootBundle.load('assets/fonts/noto/NotoSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/noto/NotoSans-Bold.ttf'));
  await en.load();
  final ar = FontLoader('Almarai')
    ..addFont(rootBundle.load('assets/fonts/almarai/Almarai-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/almarai/Almarai-Bold.ttf'));
  await ar.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

const _seed = [
  {
    "id": "1",
    "word": "ubiquitous",
    "meaning": "present everywhere",
    "example": "Phones are ubiquitous in classrooms.",
    "phonetic": "/ju\u02d0\u02c8b\u026ak.w\u026a.t\u0259s/",
    "deck": "reading",
    "added": "2026-12-12",
    "strength": 3,
    "mastered": false,
    "notes": ""
  },
  {
    "id": "2",
    "word": "mitigate",
    "meaning": "to make less severe",
    "example": "Shade trees mitigate the heat.",
    "phonetic": "/\u02c8m\u026at.\u026a.\u0261e\u026at/",
    "deck": "class",
    "added": "2026-12-14",
    "strength": 4,
    "mastered": true,
    "notes": ""
  },
  {
    "id": "3",
    "word": "tenuous",
    "meaning": "weak or slight",
    "example": "A tenuous link between the two events.",
    "phonetic": "/\u02c8ten.ju.\u0259s/",
    "deck": "exam",
    "added": "2026-12-16",
    "strength": 2,
    "mastered": false,
    "notes": "Confuses with tenable"
  },
  {
    "id": "4",
    "word": "consolidate",
    "meaning": "to combine into one",
    "example": "Consolidate the notes into a single page.",
    "phonetic": "/k\u0259n\u02c8s\u0252l.\u026a.de\u026at/",
    "deck": "listening",
    "added": "2026-12-17",
    "strength": 1,
    "mastered": false,
    "notes": ""
  },
  {
    "id": "5",
    "word": "candid",
    "meaning": "honest and direct",
    "example": "A candid answer about the delay.",
    "phonetic": "/\u02c8k\u00e6n.d\u026ad/",
    "deck": "reading",
    "added": "2026-12-18",
    "strength": 5,
    "mastered": true,
    "notes": ""
  }
];

Future<AppController> _boot({bool arabic = false}) async {
  SharedPreferences.setMockInitialValues({
    'records': jsonEncode(_seed),
    if (arabic) 'language': 'ar',
  });
  return AppController.load();
}

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 4800);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _shell(WidgetTester tester, AppController controller) async {
  await tester.pumpWidget(RoidApp(controller: controller));
  // Two pumps: the first frame starts any animated appearance (an error line,
  // a fade) and the second lands it. A single pump captures the frame where the
  // new thing is present in the tree but still transparent, which is how a
  // reserved-but-blank error line was mistaken for a defect.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// A single page in the app's own theme and scope, so a capture does not depend
/// on tapping through an animated shell.
Future<void> _page(WidgetTester tester, AppController controller, Widget page) async {
  await tester.pumpWidget(
    AppScope(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(
            controller.spec,
            Brightness.light,
            arabic: controller.arabic,
          ),
          locale: controller.arabic ? const Locale('ar') : const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: page),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() => appNow = () => DateTime(2026, 12, 15, 9));
  tearDown(() => appNow = DateTime.now);

  setUpAll(() async {
    await _loadFonts();
  });

  // The control. It is not the app: it is a fixed screen drawn through the same
  // capture path, holding the two things that went wrong in this harness before
  // (a title drawn by the harness above the app's own, and an error line caught
  // mid-fade). If the control image shows either, the harness is the suspect
  // and the app captures are not evidence.
  testWidgets('control screen', (tester) async {
    debugDisableShadows = false;
    final controller = await _boot();
    _size(tester);
    await _page(
      tester,
      controller,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Text('Control screen', style: TextStyle(fontSize: 28)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Title',
                errorText: 'This field is required',
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/control.png'),
    );
    debugDisableShadows = true;
  });
}
