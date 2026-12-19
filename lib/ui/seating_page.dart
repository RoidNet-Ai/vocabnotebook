import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import '../report/export.dart';
import 'seat_class.dart';

/// The seating tool: the room as a grid, the two rules the app can check, and
/// a count of what the grid shows rather than of what is in the store.
///
/// This screen exists because a teacher's app is three jobs, and seating is one
/// of them: it reads its own store, so seating rows never borrow the lesson
/// fields and the seat count never borrows the lesson count.
class SeatingPage extends StatelessWidget {
  const SeatingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final arabic = c.arabic;
    ExtraStoreSpec? store;
    for (final s in c.spec.extraStores) {
      if (s.screen == 'grid') store = s;
    }
    if (store == null) {
      return Scaffold(
        body: Center(
          child: Text(arabic ? 'لا يوجد جلوس في هذا التطبيق' : 'No seating in this app'),
        ),
      );
    }
    final students = c
        .extraRecordsOf(store.id)
        .where((r) => '${r['student'] ?? ''}'.trim().isNotEmpty)
        .toList();

    var rows = 0;
    var cols = 0;
    for (final r in students) {
      final row = _int(r['row']);
      final seat = _int(r['seat']);
      if (row > rows) rows = row;
      if (seat > cols) cols = seat;
    }
    if (rows < 1) rows = 1;
    if (cols < 1) cols = 1;

    Map<String, dynamic>? at(int row, int seat) {
      for (final r in students) {
        if (_int(r['row']) == row && _int(r['seat']) == seat) return r;
      }
      return null;
    }

    bool needsFront(Map<String, dynamic> r) => r['front'] == true && _int(r['row']) > 2;

    bool keepApartViolation(Map<String, dynamic> r) {
      final tag = '${r['pair'] ?? ''}'.trim();
      if (tag.isEmpty) return false;
      for (final other in students) {
        if (identical(other, r)) continue;
        if ('${other['pair'] ?? ''}'.trim() != tag) continue;
        final sideBySide = _int(other['row']) == _int(r['row']) &&
            (_int(other['seat']) - _int(r['seat'])).abs() == 1;
        final backToBack = _int(other['seat']) == _int(r['seat']) &&
            (_int(other['row']) - _int(r['row'])).abs() == 1;
        if (sideBySide || backToBack) return true;
      }
      return false;
    }

    final frontCount = students.where(needsFront).length;
    final pairTags = <String>{};
    for (final r in students) {
      if (keepApartViolation(r)) pairTags.add('${r['pair']}'.trim());
    }
    final pairCount = pairTags.length;
    final warnings = frontCount + pairCount;
    final beyondFour = students.where((r) => _int(r['row']) > 4).length;

    String initials(String name) {
      final parts = name.trim().split(RegExp(r'\s+'));
      // Arabic initials are the first letter of the first name: two Arabic
      // letters side by side read as a word, not as initials.
      if (arabic) return parts.first.characters.first.toString();
      if (parts.length == 1) return parts.first.characters.take(2).toString();
      return '${parts.first.characters.first}${parts.last.characters.first}';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          arabic ? store.record.many(true) : store.record.many(false),
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'add-student',
            tooltip: arabic ? 'أضف طالباً' : 'Add a student',
            onPressed: () async {
              final name = await showAddStudentDialog(context);
              if (name == null) return;
              await c.ensureOnRoster(name);
            },
            child: const Icon(Icons.person_add_alt),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'seat-cards',
            tooltip: arabic ? 'بطاقات المقاعد' : 'Print seat cards',
            onPressed: () async {
              final file = await buildSeatCards(c, store!.id);
              if (file == null) return;
              await shareFile(file, subject: c.spec.name(arabic));
            },
            child: const Icon(Icons.print_outlined),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: 'seat-class',
            onPressed: () => showSeatClassSheet(context, storeId: store!.id),
            icon: const Icon(Icons.event_seat_outlined),
            label: Text(arabic ? 'أجلس الصف' : 'Seat the class'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _Figures(
            seated: students.length,
            warnings: warnings,
            beyondFour: beyondFour,
            arabic: arabic,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  arabic ? 'السبورة في الأعلى' : 'The board is at the top',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 8),
                for (var row = 1; row <= rows; row++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '$row',
                            style: TextStyle(
                              fontSize: 11,
                              color: p.ink.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                        for (var seat = 1; seat <= cols; seat++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: _SeatCell(
                                student: at(row, seat),
                                initials: initials,
                                warn: (s) =>
                                    needsFront(s) || keepApartViolation(s),
                                arabic: arabic,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _WarningList(
            students: students,
            needsFront: needsFront,
            keepApart: keepApartViolation,
            arabic: arabic,
          ),
          const SizedBox(height: 14),
          _Section(
            title: arabic ? 'الغرفة' : 'The room',
            lines: [
              arabic
                  ? '$rows صفوف × $cols مقاعد = ${rows * cols} مقاعد، منها ${students.length} مشغولة'
                  : '$rows rows × $cols seats = ${rows * cols} desks, ${students.length} of them taken',
              arabic
                  ? 'السبورة في الأعلى، والصف الأول أقربها'
                  : 'The board is at the top; row 1 is nearest to it',
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: arabic ? 'الصفوف' : 'By row',
            lines: [
              for (var row = 1; row <= rows; row++)
                arabic
                    ? 'الصف $row: ${_arSeated(students.where((r) => _int(r['row']) == row).length)}'
                    : 'Row $row: ${students.where((r) => _int(r['row']) == row).length} seated',
            ],
          ),
          const SizedBox(height: 10),
          _Section(
            title: arabic ? 'القواعد التي يفحصها التطبيق' : 'The rules this checks',
            lines: [
              arabic
                  ? 'التفريق: ${pairTags.isEmpty ? 'لا ثنائيات مسجّلة' : '${pairTags.length} ثنائي مسجّل، $pairCount مخالفة'}'
                  : 'Keep-apart: ${pairTags.isEmpty ? 'no pairs recorded' : '${pairTags.length} pair${pairTags.length == 1 ? '' : 's'} recorded, $pairCount violation${pairCount == 1 ? '' : 's'}'}',

              arabic
                  ? (frontCount == 0
                      ? 'المقدمة: ${students.where((r) => r['front'] == true).length} من ${students.length} يحتاجونها، ولا أحد منهم في غير موضعه'
                      : 'المقدمة: ${students.where((r) => r['front'] == true).length} من ${students.length} يحتاجونها، و$frontCount منهم في غير موضعه')
                  : 'Front row: ${students.where((r) => r['front'] == true).length} of ${students.length} need it, $frontCount in the wrong row',
              arabic
                  ? 'البعد عن السبورة: $beyondFour من ${students.length} بعد الصف الرابع'
                  : 'Distance from the board: $beyondFour of ${students.length} sit beyond row 4',
            ],
          ),
          const SizedBox(height: 12),
          Text(
            arabic
                ? 'التحذير واحد لكل ما يلزم إصلاحه: طالب في الصف الخطأ، أو ثنائي مطلوب تفريقه متجاوراً. العدّ يقيس المقاعد المعروضة.'
                : 'A warning is one thing to fix: a student in the wrong row, or a keep-apart pair sitting together. The counts measure the seats shown.',
            style: TextStyle(fontSize: 11, height: 1.4, color: p.ink.withValues(alpha: 0.5)),
          ),
        ],
      ),
    );
  }
}

int _int(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}'.trim()) ?? 0;
}

class _Figures extends StatelessWidget {
  const _Figures({
    required this.seated,
    required this.warnings,
    required this.beyondFour,
    required this.arabic,
  });

  final int seated;
  final int warnings;
  final int beyondFour;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    Widget figure(String value, String label, {Color? colour}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            margin: const EdgeInsetsDirectional.only(end: 8),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: colour ?? p.primary,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: p.ink.withValues(alpha: 0.6)),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        figure('$seated', arabic ? 'في مقاعدهم' : 'seated'),
        figure(
          '$warnings',
          arabic
              ? (warnings == 1 ? 'تحذير واحد' : '$warnings تحذيرات')
              : (warnings == 1 ? 'warning' : 'warnings'),
          colour: warnings == 0 ? p.primary : p.accent,
        ),
        figure('$beyondFour', arabic ? 'بعد الصف الرابع' : 'beyond row 4'),
      ],
    );
  }
}

class _SeatCell extends StatelessWidget {
  const _SeatCell({
    required this.student,
    required this.initials,
    required this.warn,
    required this.arabic,
  });

  final Map<String, dynamic>? student;
  final String Function(String) initials;
  final bool Function(Map<String, dynamic>) warn;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final s = student;
    final flagged = s != null && warn(s);
    return Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // A flagged seat is the only coloured one. An ordinary seat keeps the
        // card's own surface, because a tint on every desk reads as a warning on
        // every desk and the count then contradicts the picture.
        color: s == null
            ? Colors.transparent
            : (flagged ? p.accent.withValues(alpha: 0.22) : p.ink.withValues(alpha: 0.05)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: s == null
              ? p.ink.withValues(alpha: 0.10)
              : (flagged ? p.accent : p.ink.withValues(alpha: 0.18)),
        ),
      ),
      child: s == null
          ? const SizedBox.shrink()
          : Text(
              initials('${s['student']}'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: flagged ? p.accent : p.ink,
              ),
            ),
    );
  }
}

class _WarningList extends StatelessWidget {
  const _WarningList({
    required this.students,
    required this.needsFront,
    required this.keepApart,
    required this.arabic,
  });

  final List<Map<String, dynamic>> students;
  final bool Function(Map<String, dynamic>) needsFront;
  final bool Function(Map<String, dynamic>) keepApart;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final lines = <String>[];
    final seenPairs = <String>{};
    for (final s in students) {
      if (needsFront(s)) {
        lines.add(arabic
            ? '${s['student']} يحتاج المقدمة وهو في الصف ${_int(s['row'])}'
            : '${s['student']} needs the front and sits in row ${_int(s['row'])}');
      }
      final tag = '${s['pair'] ?? ''}'.trim();
      if (tag.isNotEmpty && keepApart(s) && seenPairs.add(tag)) {
        lines.add(arabic
            ? 'ثنائي «$tag» متجاور'
            : 'Keep-apart pair "$tag" is sitting together');
      }
    }
    if (lines.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          arabic ? 'لا تحذيرات: القواعد محترمة كما هي الآن.' : 'No warnings: the rules hold as it stands.',
          style: TextStyle(fontSize: 12, color: p.ink.withValues(alpha: 0.7)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: p.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(line, style: TextStyle(fontSize: 12, color: p.ink)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.ink.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.ink.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: TextStyle(fontSize: 12, height: 1.35, color: p.ink.withValues(alpha: 0.75)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Seated counts in the Arabic a register uses: two take the dual, three to ten
/// the plural, and above that the counted singular.
String _arSeated(int n) {
  if (n == 0) return 'لا أحد';
  if (n == 1) return 'طالب واحد';
  if (n == 2) return 'طالبان';
  if (n <= 10) return '$n طلاب';
  return '$n طالباً';
}

/// One child, one name: the roster is the only list of children the app has,
/// and this is where a teacher adds to it. The register and the marking grid
/// read the same rows.
Future<String?> showAddStudentDialog(BuildContext context) async {
  final c = AppScope.of(context);
  final arabic = c.arabic;
  final field = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(arabic ? 'أضف طالباً' : 'Add a student'),
      content: TextField(
        controller: field,
        autofocus: true,
        decoration: InputDecoration(
          labelText: arabic ? 'الاسم' : 'Name',
          hintText: arabic ? 'مثال: منى صالح' : 'e.g. Mona Saleh',
        ),
        onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(c.strings.t('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(field.text.trim()),
          child: Text(c.strings.t('save')),
        ),
      ],
    ),
  );
  field.dispose();
  if (name == null || name.isEmpty) return null;
  return name;
}
