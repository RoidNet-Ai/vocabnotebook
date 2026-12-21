import '../core/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/store.dart';

/// Seats a whole class from a pasted list. The competitor's whole convenience is
/// that you do not place thirty names by hand, so this does the same thing and
/// then respects the two rules the app already checks: a keep-apart pair is not
/// put side by side or back to back, and a student who needs the front lands in
/// the first two rows.
Future<void> showSeatClassSheet(BuildContext context, {String? storeId}) async {
  final c = AppScope.of(context);
  final arabic = c.arabic;
  final p = Palette.of(c.spec, Theme.of(context).brightness);
  final names = TextEditingController();
  var layout = 0; // 0 rows, 1 pairs, 2 horseshoe
  var columns = 6;
  // An empty box and a tap used to return in silence, which reads as a broken
  // button. The sheet now says what is missing, in the field's own error line.
  var emptyTap = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              arabic ? 'أجلس الصف' : 'Seat the class',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              arabic
                  ? 'الصق الأسماء، اسماً في كل سطر. الأزواج المفروقة والمقاعد الأمامية تُحترم.'
                  : 'Paste the names, one per line. Keep-apart pairs and front-row needs are respected.',
              style: TextStyle(fontSize: 12, color: p.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: names,
              maxLines: 5,
              minLines: 3,
              onChanged: (_) {
                if (emptyTap) setSheet(() => emptyTap = false);
              },
              decoration: InputDecoration(
                hintText: 'Ali Hassan\nMariam Yusuf\nOmar Khalid',
                errorText: emptyTap
                    ? (arabic
                          ? 'الصق اسماً واحداً على الأقل.'
                          : 'Paste at least one name.')
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: layout,
                    decoration: InputDecoration(
                      labelText: arabic ? 'الترتيب' : 'Layout',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(value: 0, child: Text(arabic ? 'صفوف' : 'Rows')),
                      DropdownMenuItem(value: 1, child: Text(arabic ? 'ثنائيات' : 'Pairs')),
                      DropdownMenuItem(value: 2, child: Text(arabic ? 'حدوة' : 'Horseshoe')),
                    ],
                    onChanged: (v) => setSheet(() => layout = v ?? 0),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 110,
                  child: DropdownButtonFormField<int>(
                    initialValue: columns,
                    decoration: InputDecoration(
                      labelText: arabic ? 'الأعمدة' : 'Columns',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final n in [4, 5, 6, 7, 8])
                        DropdownMenuItem(value: n, child: Text('$n')),
                    ],
                    onChanged: (v) => setSheet(() => columns = v ?? 6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      final list = names.text
                          .split(RegExp(r'[\n,;]+'))
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      if (list.isEmpty) {
                        setSheet(() => emptyTap = true);
                        return;
                      }
                      final seated = _seat(
                        c,
                        names: list,
                        layout: layout,
                        columns: columns,
                        storeId: storeId,
                      );
                      Navigator.of(sheetContext).pop();
                      if (storeId == null) {
                        await c.replaceAll(seated);
                      } else {
                        await c.replaceExtra(storeId, seated);
                      }
                    },
                    child: Text(arabic ? 'أجلسهم' : 'Seat them'),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(arabic ? 'إلغاء' : 'Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

List<Map<String, dynamic>> _seat(
  AppController c, {
  required List<String> names,
  required int layout,
  required int columns,
  String? storeId,
}) {
  // In a merged app the class list is its own store, so the seating action reads
  // and writes that store and never the lesson records beside it.
  final source = storeId == null ? c.records : c.extraRecordsOf(storeId);
  final existing = {for (final r in source) '${r['student'] ?? ''}': r};
  final front = <String>{
    for (final r in source)
      if (r['front'] == true) '${r['student'] ?? ''}',
  };
  final pairs = <String, String>{
    for (final r in source)
      if ('${r['pair'] ?? ''}'.isNotEmpty) '${r['student'] ?? ''}': '${r['pair']}',
  };

  // Front-row needs are placed first so they can take the first two rows before
  // anyone else does; the rest follow in the order the teacher pasted them.
  final ordered = [
    ...names.where(front.contains),
    ...names.where((n) => !front.contains(n)),
  ];

  final rows = (ordered.length / columns).ceil().clamp(1, 20);
  final seats = <List<int>>[];
  if (layout == 2) {
    // Horseshoe: along the back of the room, down the right side, along the
    // front, then down the left, which is how the shape is actually walked.
    for (var s = 1; s <= columns; s++) {
      seats.add([rows, s]);
    }
    for (var r = rows - 1; r >= 1; r--) {
      seats.add([r, columns]);
    }
    for (var s = columns - 1; s >= 2; s--) {
      seats.add([1, s]);
    }
    for (var r = 2; r < rows; r++) {
      seats.add([r, 1]);
    }
  } else if (layout == 1) {
    // Pairs: two desks together, then a gap, so column order runs across pairs.
    for (var r = 1; r <= rows; r++) {
      for (var block = 0; block < (columns / 2).ceil(); block++) {
        for (var side = 0; side < 2; side++) {
          final s = block * 2 + side + 1;
          if (s <= columns) seats.add([r, s]);
        }
      }
    }
  } else {
    for (var r = 1; r <= rows; r++) {
      for (var s = 1; s <= columns; s++) {
        seats.add([r, s]);
      }
    }
  }

  bool clashes(String name, int row, int seat, Map<String, List<int>> placed) {
    final tag = pairs[name];
    if (tag == null) return false;
    for (final entry in placed.entries) {
      if (pairs[entry.key] != tag) continue;
      final other = entry.value;
      if (other[0] == row && (other[1] - seat).abs() == 1) return true;
      if (other[1] == seat && (other[0] - row).abs() == 1) return true;
    }
    return false;
  }

  final placed = <String, List<int>>{};
  final used = <String>{};
  final today = isoDate(Clock.now());
  final out = <Map<String, dynamic>>[];

  for (final name in ordered) {
    final wantsFront = front.contains(name);
    List<int>? chosen;
    for (final seat in seats) {
      if (used.contains('${seat[0]}:${seat[1]}')) continue;
      if (wantsFront && seat[0] > 2) continue;
      if (clashes(name, seat[0], seat[1], placed)) continue;
      chosen = seat;
      break;
    }
    // Nothing free that satisfies the rules: take the next free seat rather than
    // leave the student standing, and let the warning count say so afterwards.
    chosen ??= seats.firstWhere(
      (seat) => !used.contains('${seat[0]}:${seat[1]}'),
      orElse: () => [rows, columns],
    );
    used.add('${chosen[0]}:${chosen[1]}');
    placed[name] = chosen;
    final previous = existing[name];
    out.add({
      ...?previous,
      'id': previous?['id'] ?? '${Clock.now().microsecondsSinceEpoch}$name'.hashCode.toString(),
      'student': name,
      'row': chosen[0],
      'seat': chosen[1],
      'pair': pairs[name] ?? '',
      'front': wantsFront,
      'added': previous?['added'] ?? today,
      'notes': previous?['notes'] ?? '',
    });
  }
  return out;
}
