import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';

import '../core/theme.dart';
import '../core/l10n.dart';
import '../data/store.dart';
import 'figures.dart';
import 'seat_class.dart';

/// The clock the UI reads. Tests pin it so goldens do not drift with the
/// calendar; production leaves it as the wall clock.
DateTime Function() appNow = DateTime.now;

/// The one screen an app has and no other does.
///
/// Each app names its own signature in `assets/spec.json` ("signature"), and
/// this file builds it from that app's own records and fields. An app without a
/// signature gets nothing extra: the engine's home surface is the default, not
/// the fallback that hides a missing screen.
Widget? signatureBlock(AppController c, BuildContext context) {
  final arabic = c.arabic;
  switch (c.spec.signature) {
    case 'registergrid':
      return _RegisterGrid(c: c, arabic: arabic);
    case 'reportcard':
      return _ReportCard(c: c, arabic: arabic);
    case 'weekgrid':
      return _WeekGrid(c: c, arabic: arabic);
    case 'plantimeline':
      return _PlanTimeline(c: c, arabic: arabic);
    case 'referencepreview':
      return _ReferencePreview(c: c, arabic: arabic);
    case 'shelf':
      return _Shelf(c: c, arabic: arabic);
    case 'countdowndial':
      return _CountdownDial(c: c, arabic: arabic);
    case 'wordcard':
      return _WordCard(c: c, arabic: arabic);
    case 'rubricgrid':
      return _RubricGrid(c: c, arabic: arabic);
    case 'cardstack':
      return _CardStack(c: c, arabic: arabic);
    case 'roomgrid':
      return _RoomGrid(c: c, arabic: arabic);
    default:
      return null;
  }
}

String _dot(String value) => value.isEmpty ? '' : '$value.';

String _text(Map<String, dynamic> record, String field) =>
    '${record[field] ?? ''}'.trim();

num _num(Map<String, dynamic> record, String field) {
  final v = record[field];
  if (v is num) return v;
  return num.tryParse('$v') ?? 0;
}

DateTime? _date(Map<String, dynamic> record, String field) {
  final raw = _text(record, field);
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

class _SignatureCard extends StatelessWidget {
  const _SignatureCard({
    required this.title,
    required this.child,
    this.trailing,
  });
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Attendance: today's register as a grid of students, one tap per status.
/// This is the screen a teacher photographs instead of explaining the app.
class _RegisterGrid extends StatefulWidget {
  const _RegisterGrid({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  State<_RegisterGrid> createState() => _RegisterGridState();
}

class _RegisterGridState extends State<_RegisterGrid> {
  static const _cycle = ['present', 'late', 'absent', 'excused'];

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final arabic = widget.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final records = c.sortedRecords;
    if (records.isEmpty) return const SizedBox.shrink();

    // The newest date in the register is the register being taken.
    DateTime? newest;
    for (final r in records) {
      final d = _date(r, 'date');
      if (d != null && (newest == null || d.isAfter(newest))) newest = d;
    }
    final today = records.where((r) {
      final d = _date(r, 'date');
      return newest != null &&
          d != null &&
          d.year == newest.year &&
          d.month == newest.month &&
          d.day == newest.day;
    }).toList();
    if (today.isEmpty) return const SizedBox.shrink();

    // The class list is the roster on the newest register; starting today's
    // register is one tap that marks everyone present, and the teacher then taps
    // only the exceptions. That is the whole speed advantage a register app has.
    final now = appNow();
    final roster = <String, String>{};
    for (final r in today) {
      final name = _text(r, 'student');
      if (name.isNotEmpty) roster[name] = _text(r, 'class');
    }
    final alreadyToday = records
        .where((r) {
          final d = _date(r, 'date');
          return d != null &&
              d.year == now.year &&
              d.month == now.month &&
              d.day == now.day;
        })
        .map((r) => _text(r, 'student'))
        .toSet();
    final missing = roster.keys
        .where((n) => !alreadyToday.contains(n))
        .toList();

    Future<void> startToday() async {
      final stamp = appNow().microsecondsSinceEpoch;
      final next = [...records];
      for (var i = 0; i < missing.length; i++) {
        next.add({
          'id': '${stamp + i}',
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          'student': missing[i],
          'class': roster[missing[i]] ?? '',
          'date': isoDate(now),
          'status': 'present',
          'minutesLate': 0,
          'reason': '',
          'notified': false,
          'notes': '',
        });
      }
      await c.replaceAll(next);
    }

    final klass = _text(today.first, 'class');

    String label(String status) => switch (status) {
      'present' => arabic ? 'حاضر' : 'Present',
      'late' => arabic ? 'متأخر' : 'Late',
      'absent' => arabic ? 'غائب' : 'Absent',
      'excused' => arabic ? 'بعذر' : 'Excused',
      _ => status,
    };

    Color colour(String status) => switch (status) {
      'present' => p.primary,
      'late' => p.accent,
      'absent' => const Color(0xFFB3261E),
      _ => p.ink.withValues(alpha: 0.45),
    };

    return _SignatureCard(
      title: arabic ? 'سجل اليوم' : "Today's register",
      trailing: Text(
        klass,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: p.ink.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in today)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final current = _text(r, 'status');
                    final next =
                        _cycle[(_cycle.indexOf(current) + 1) % _cycle.length];
                    final copy = Map<String, dynamic>.from(r)
                      ..['status'] = next;
                    await c.saveRecord(copy);
                    if (mounted) setState(() {});
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colour(_text(r, 'status')).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colour(_text(r, 'status')),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _text(r, 'student'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label(_text(r, 'status')),
                          style: TextStyle(
                            fontSize: 12,
                            color: colour(_text(r, 'status')),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          RegisterFigure(
            counts: [
              today.where((r) => _text(r, 'status') == 'present').length,
              today.where((r) => _text(r, 'status') == 'late').length,
              today.where((r) => _text(r, 'status') == 'absent').length,
              today.where((r) => _text(r, 'status') == 'excused').length,
            ],
            colours: [
              p.primary,
              p.accent,
              const Color(0xFFB3261E),
              p.ink.withValues(alpha: 0.35),
            ],
            label: arabic ? 'لا سجل اليوم' : 'No register today',
          ),
          if (missing.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: startToday,
                icon: const Icon(Icons.done_all, size: 18),
                label: Text(
                  arabic
                      ? 'ابدأ سجل اليوم (${missing.length} غائب عن السجل)'
                      : "Start today's register (${missing.length} not on it)",
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Gradebook: a report card for the first student, weighted by category.
class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final records = c.sortedRecords
        .where((r) => _text(r, 'student').isNotEmpty)
        .toList();
    if (records.isEmpty) return const SizedBox.shrink();
    final student = _text(records.first, 'student');
    final mine = records.where((r) => _text(r, 'student') == student).toList();

    String categoryLabel(String id) {
      final f = c.spec.fields.where((x) => x.id == 'category').toList();
      if (f.isNotEmpty) {
        for (final o in f.first.options) {
          if (o.id == id) return o.label(arabic);
        }
      }
      return id;
    }

    final byCategory = <String, List<double>>{};
    for (final r in mine) {
      final outOf = _num(r, 'outOf');
      if (outOf <= 0) continue;
      final pct = _num(r, 'score') / outOf * 100;
      final key = _text(r, 'category').isEmpty ? 'other' : _text(r, 'category');
      byCategory.putIfAbsent(key, () => <double>[]).add(pct);
    }
    final weights = <String, double>{};
    for (final r in mine) {
      final key = _text(r, 'category').isEmpty ? 'other' : _text(r, 'category');
      final w = _num(r, 'weight').toDouble();
      if (w > 0) weights[key] = w;
    }
    double totalWeight = weights.values.fold(0, (a, b) => a + b);
    if (totalWeight <= 0) totalWeight = byCategory.length.toDouble();
    double weighted = 0;
    byCategory.forEach((key, list) {
      final avg = list.reduce((a, b) => a + b) / list.length;
      final w = weights[key] ?? 1;
      weighted += avg * w;
    });
    final finalPct = totalWeight == 0 ? 0.0 : weighted / totalWeight;

    // How much of the term is already decided: a marked assignment has its
    // weight banked, an unmarked one still has its weight to come.
    // Weight belongs to the assignment, not to each student's row, so an
    // assignment counts once however many students sit it.
    final split = termWeightSplit(records);
    final termWeight = split.decided + split.remaining;
    final decidedWeight = split.decided;
    final remainingWeight = split.remaining;
    final decidedPct = termWeight == 0 ? 0.0 : decidedWeight / termWeight * 100;
    final remainingPct = 100 - decidedPct;

    return _SignatureCard(
      title: arabic ? 'بطاقة الطالب' : 'Report card',
      trailing: Text(
        student,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: p.ink.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${finalPct.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: p.primary,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  arabic ? 'الدرجة الموزونة' : 'weighted grade',
                  style: TextStyle(
                    color: p.ink.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final entry in byCategory.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          categoryLabel(entry.key),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${(entry.value.reduce((a, b) => a + b) / entry.value.length).toStringAsFixed(0)}%',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value:
                          (entry.value.reduce((a, b) => a + b) /
                                  entry.value.length /
                                  100)
                              .clamp(0, 1),
                      minHeight: 8,
                      backgroundColor: p.ink.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(p.primary),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          WeightFigure(
            decided: decidedWeight,
            remaining: remainingWeight,
            colour: p.primary,
            track: p.ink.withValues(alpha: 0.08),
            label: arabic
                ? '${decidedPct.toStringAsFixed(0)}٪ من وزن الفصل محسوم، و${remainingPct.toStringAsFixed(0)}٪ لم يُقيَّم بعد'
                : '${decidedPct.toStringAsFixed(0)}% of the term weight decided, ${remainingPct.toStringAsFixed(0)}% still to grade',
          ),
        ],
      ),
    );
  }
}

/// Lesson planner: the week as a grid, one column per weekday.
///
/// The strip opens on today's column, not on Monday: a card titled "This week"
/// that starts four days back reads as the wrong week. The right edge fades so
/// the half-column at the edge is a visible hint that the week continues
/// instead of a clipped column.
class _WeekGrid extends StatefulWidget {
  const _WeekGrid({required this.c, required this.arabic, this.storeId});
  final AppController c;
  final bool arabic;

  /// Which store the week is drawn from: null is the app's primary records,
  /// a store id is a second collection (the plan of a merged app). The card
  /// reads that store's own field names, so the same week works for lessons
  /// and for anything else a spec keeps as its own collection.
  final String? storeId;

  @override
  State<_WeekGrid> createState() => _WeekGridState();
}

class _WeekGridState extends State<_WeekGrid> {
  static const double _columnWidth = 118;
  static const double _gap = 8;
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    final todayIndex = weekDayIndex(appNow());
    // One column of context before today, so today is not jammed against the
    // left edge, and the days after it stay reachable by scrolling.
    final offset = (todayIndex - 1) * (_columnWidth + _gap);
    _scroll = ScrollController(initialScrollOffset: offset < 0 ? 0 : offset);
    // In a right-to-left layout the strip starts at its right edge, so the same
    // offset lands at the wrong end of the week: the Arabic frame opened on
    // Saturday with the earlier days clipped. Position it from the other edge
    // once the strip has a width.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (Directionality.of(context) != TextDirection.rtl) return;
      final max = _scroll.position.maxScrollExtent;
      final target = (max - offset).clamp(0.0, max);
      if ((_scroll.offset - target).abs() > 0.5) _scroll.jumpTo(target);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final arabic = widget.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final store = widget.storeId == null ? null : c.extraStore(widget.storeId!);
    final record = store?.record ?? c.spec.record;
    final rows = store == null
        ? c.sortedRecords
        : [...c.extraRecordsOf(store.id)]..sort((a, b) {
            final da = _date(a, record.dateField);
            final db = _date(b, record.dateField);
            if (da == null) return 1;
            if (db == null) return -1;
            return da.compareTo(db);
          });
    final records = rows
        .where((r) => _date(r, record.dateField) != null)
        .toList();
    if (records.isEmpty && store != null) {
      // A store with nothing in it yet still owns its screen: the week is the
      // empty week, not a blank tab.
    }
    if (records.isEmpty) return const SizedBox.shrink();
    final now = appNow();
    final today = DateTime(now.year, now.month, now.day);
    // One week start for the whole app: Sunday. The strip, the day cards and
    // the counter all come from weekStart, so a lesson on a Sunday lands in the
    // first column instead of wrapping to the last.
    final firstDay = weekStart(today);
    final days = List.generate(7, (i) => firstDay.add(Duration(days: i)));
    const namesEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const namesAr = [
      'الأحد',
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
    ];

    final thisMonday = firstDay;
    final lastMonday = firstDay.subtract(const Duration(days: 7));
    bool inWeek(DateTime d, DateTime start) {
      final end = start.add(const Duration(days: 7));
      return !d.isBefore(start) && d.isBefore(end);
    }

    final lastWeek = records.where((r) {
      final d = _date(r, record.dateField);
      return d != null && inWeek(d, lastMonday);
    }).toList();
    final already = records
        .where((r) {
          final d = _date(r, record.dateField);
          return d != null && inWeek(d, thisMonday);
        })
        .map((r) => '${_text(r, record.groupField)}|${_text(r, record.titleField)}')
        .toSet();

    Future<void> copyLastWeek() async {
      final stamp = appNow().microsecondsSinceEpoch;
      final next = [...(store == null ? c.records : c.extraRecordsOf(store.id))];
      var i = 0;
      for (final r in lastWeek) {
        final key = '${_text(r, record.groupField)}|${_text(r, record.titleField)}';
        if (already.contains(key)) continue;
        final d = _date(r, record.dateField)!.add(const Duration(days: 7));
        next.add({
          ...r,
          'id': '${stamp + i++}',
          'createdAt': now.toIso8601String(),
          'updatedAt': now.toIso8601String(),
          record.dateField: isoDate(d),
          if (record.doneField.isNotEmpty) record.doneField: false,
        });
      }
      if (store == null) {
        await c.replaceAll(next);
      } else {
        await c.replaceExtra(store.id, next);
      }
    }

    // Minutes per day, from the same rows the columns show. A teacher plans in
    // periods, and a week of seven lesson titles with no time on it does not say
    // whether the week is full or empty.
    final amountField = record.amountField;
    final amountIsMoney =
        (store == null ? c.spec.field(amountField) : store.field(amountField))
                ?.isMoney ??
            false;
    final dayMinutes = <num>[
      for (var i = 0; i < 7; i++)
        amountField.isEmpty || amountIsMoney
            ? 0
            : records.where((r) {
                final d = _date(r, record.dateField);
                return d != null &&
                    d.year == days[i].year &&
                    d.month == days[i].month &&
                    d.day == days[i].day;
              }).fold<num>(0, (a, r) {
                final v = r[amountField];
                if (v is num) return a + v;
                return a + (num.tryParse('${v ?? ''}'.trim()) ?? 0);
              }),
    ];

    return _SignatureCard(
      title: arabic ? 'أسبوعي' : 'This week',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShaderMask(
            // Fades the last sliver of the strip so a partial column reads as
            // "the week continues" rather than as a cut-off card.
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
              stops: [0.0, 0.90, 1.0],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < 7; i++)
                    Container(
                      width: _columnWidth,
                      margin: const EdgeInsetsDirectional.only(end: _gap),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: p.ink.withValues(
                          alpha: i == weekDayIndex(now) ? 0.08 : 0.04,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: i == weekDayIndex(now)
                            ? Border.all(color: p.primary, width: 1.5)
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                arabic ? namesAr[i] : namesEn[i],
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (i == weekDayIndex(now)) ...[
                                const SizedBox(width: 4),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: p.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (dayMinutes[i] > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                arabic
                                    ? '${dayMinutes[i]} دقيقة'
                                    : '${dayMinutes[i]} min',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: p.ink.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          for (final r in records.where((r) {
                            final d = _date(r, record.dateField);
                            return d != null &&
                                d.year == days[i].year &&
                                d.month == days[i].month &&
                                d.day == days[i].day;
                          }))
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: p.primary.withValues(
                                  alpha: (record.doneField.isNotEmpty &&
                                          r[record.doneField] == true)
                                      ? 0.2
                                      : 0.1,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${_text(r, record.groupField)} · ${_text(r, record.titleField)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1.3,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          WeekFigure(
            counts: [
              for (var i = 0; i < 7; i++)
                records.where((r) {
                  final d = _date(r, record.dateField);
                  return d != null &&
                      d.year == days[i].year &&
                      d.month == days[i].month &&
                      d.day == days[i].day;
                }).length,
            ],
            todayIndex: weekDayIndex(now),
            colour: p.primary,
            track: p.ink.withValues(alpha: 0.06),
            names: arabic
                ? const ['أح', 'اث', 'ثل', 'أر', 'خم', 'جم', 'سب']
                : const ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'],
          ),
          if (lastWeek.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: copyLastWeek,
                icon: const Icon(Icons.content_copy, size: 18),
                label: Text(
                  arabic ? 'انسخ خطة الأسبوع الماضي' : "Copy last week's plan",
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The week card, for any store. A screen outside the home signature draws the
/// same card over the store it owns, so a merged app has one week view rather
/// than a second one that drifts.
class WeekPlanCard extends StatelessWidget {
  const WeekPlanCard({super.key, this.storeId});
  final String? storeId;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return _WeekGrid(c: c, arabic: c.arabic, storeId: storeId);
  }
}

/// Study planner: today's plan as a timeline, with the countdown beside it.
/// Days as a person writes them: one day, two days, and the Arabic four forms.
String _enDays(int n) => n == 1 ? '1 day' : '$n days';
String _arTopics(int n) {
  if (n == 1) return 'موضوع واحد متبقٍ';
  if (n == 2) return 'موضوعان متبقيان';
  if (n <= 10) return '$n مواضيع متبقية';
  return '$n موضوعاً متبقياً';
}
String _arDays(int n) {
  if (n == 1) return 'يوم واحد';
  if (n == 2) return 'يومين';
  if (n <= 10) return '$n أيام';
  return '$n يوماً';
}

String _arEveryDays(int n) {
  if (n == 2) return 'جلسة كل يومين';
  if (n <= 10) return 'جلسة كل $n أيام';
  return 'جلسة كل $n يوماً';
}

class _PlanTimeline extends StatelessWidget {
  const _PlanTimeline({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  /// One 50-minute session, the unit the app's own calculator uses (1 h = 1.2).
  static const _sessionsPerHour = 1.2;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final records = c.sortedRecords.where((r) => !c.isDone(r)).toList();
    if (records.isEmpty) return const SizedBox.shrink();

    // The question this screen exists to answer is forward-looking: can I cover
    // what is left before the exam. So every figure here is about the work
    // remaining and the days remaining, and each row can be recomputed from the
    // two numbers printed beside it.
    final today = appNow();
    final todayDay = DateTime(today.year, today.month, today.day);
    final bySubject = <String, List<Map<String, dynamic>>>{};
    for (final r in records) {
      final subject = _text(r, 'subject');
      bySubject.putIfAbsent(subject, () => []).add(r);
    }

    final rows = <Map<String, Object>>[];
    var totalHours = 0.0;
    var nearestDays = 1 << 30;
    bySubject.forEach((subject, list) {
      final hours = list.fold<double>(0, (a, r) => a + _num(r, 'hours').toDouble());
      totalHours += hours;
      var days = 1;
      for (final r in list) {
        final d = parseDate(_text(r, 'session'));
        if (d == null) continue;
        final diff = DateTime(d.year, d.month, d.day).difference(todayDay).inDays;
        if (diff >= 0 && diff < nearestDays) nearestDays = diff;
        if (diff >= 0 && diff + 1 > days) days = diff + 1;
      }
      // Whole sessions per day when the work needs at least one a day. Below
      // that, a daily count rounds up to a number three times the work, which a
      // reader cannot get back out of the hours and days printed beside it, so
      // the row states the cadence instead: one session every N days.
      final exact = hours * _sessionsPerHour / days;
      final sessions = exact.ceil();
      // A session every N days: N is 1/exact, not days/exact, or the row
      // divides by the daily rate twice and reads four times the cadence.
      final everyDays = exact > 0 && exact < 1 ? (1 / exact).round() : 0;
      rows.add({
        'subject': subject,
        'hours': hours,
        'days': days,
        'sessions': sessions,
        'everyDays': everyDays,
        'topics': list.length,
      });
    });
    rows.sort((a, b) => (a['days'] as int).compareTo(b['days'] as int));
    final daysLeft = nearestDays == (1 << 30) ? 0 : nearestDays + 1;

    return _SignatureCard(
      title: arabic ? 'ما تبقّى قبل الامتحان' : 'What is left before the exam',
      trailing: Text(
        '${totalHours.toStringAsFixed(1)} ${arabic ? 'ساعة' : 'h'}',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            arabic
                ? '${_arTopics(records.length)} · ${_arDays(daysLeft)} حتى أقرب جلسة'
                : '${records.length} topics left · ${_enDays(daysLeft)} to the nearest session',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 10),
          for (final row in rows) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row['subject'] as String,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        arabic
                            ? '${(row['hours'] as double).toStringAsFixed(1)} ساعة · ${_arDays(row['days'] as int)}'
                            : '${(row['hours'] as double).toStringAsFixed(1)} h · ${_enDays(row['days'] as int)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.ink.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  (row['everyDays'] as int) > 1
                      ? (arabic
                          ? _arEveryDays(row['everyDays'] as int)
                          : '1 session every ${row['everyDays']} days')
                      : (arabic
                          ? '${arUnit(row['sessions'] as int, one: 'جلسة', two: 'جلستان', few: 'جلسات', many: 'جلسة')}/يوم'
                          : '${row['sessions']} session${(row['sessions'] as int) == 1 ? '' : 's'}/day'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Text(
            arabic
                ? 'الجلسة 50 دقيقة، أي 1.2 جلسة لكل ساعة.'
                : 'A session is 50 minutes, so 1.2 sessions an hour.',
            style: TextStyle(
              fontSize: 11,
              color: p.ink.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Citation: the same reference in three styles, side by side, with a copy
/// button that puts the whole list on the clipboard.
class _ReferencePreview extends StatefulWidget {
  const _ReferencePreview({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  State<_ReferencePreview> createState() => _ReferencePreviewState();
}

class _ReferencePreviewState extends State<_ReferencePreview> {
  int _style = 0;

  static const _styles = ['APA 7', 'MLA 9', 'Harvard', 'Chicago', 'IEEE'];

  String _format(Map<String, dynamic> r, int style) {
    final author = _text(r, 'author');
    final title = _text(r, 'title');
    final year = _text(r, 'year');
    final publisher = _text(r, 'publisher');
    final url = _text(r, 'url');
    final journal = _text(r, 'journal');
    final pages = _text(r, 'pages');
    final accessed = _text(r, 'accessed');
    // A journal article and a web page do not read alike in any style, so the
    // source type decides where the journal, the pages and the access date sit.
    final isArticle = journal.isNotEmpty;
    final isWeb = journal.isEmpty && url.isNotEmpty;
    switch (style) {
      case 1: // MLA 9
        final parts = <String>[
          if (author.isNotEmpty) '$author.',
          if (title.isNotEmpty) '"""$title""".',
          if (publisher.isNotEmpty) '$publisher,',
          if (year.isNotEmpty) '$year.',
          if (url.isNotEmpty) '$url.',
        ];
        return parts.join(' ');
      case 3: // Chicago (bibliography form)
        final parts = <String>[
          if (author.isNotEmpty) '$author.',
          _dot(title),
          if (publisher.isNotEmpty && year.isNotEmpty)
            '$publisher, $year.'
          else if (year.isNotEmpty)
            '$year.',
          if (url.isNotEmpty) url,
        ];
        return parts.join(' ').trim();
      case 4: // IEEE, numbered in order of appearance
        final parts = <String>[
          if (author.isNotEmpty) '$author,',
          if (title.isNotEmpty) '"$title,"',
          if (publisher.isNotEmpty) '$publisher,',
          if (year.isNotEmpty) '$year.',
          if (url.isNotEmpty) url,
        ];
        return parts.join(' ').trim();
      case 2: // Harvard
        final parts = <String>[
          if (author.isNotEmpty) author,
          if (year.isNotEmpty) '($year)',
          _dot(title),
          _dot(publisher),
          if (url.isNotEmpty) 'Available at: $url',
        ];
        return parts.join(' ').trim();
      default: // APA 7
        final parts = <String>[
          if (author.isNotEmpty) author,
          if (year.isNotEmpty) '($year).',
          _dot(title),
          if (isArticle) _dot(journal),
          if (!isArticle) _dot(publisher),
          if (pages.isNotEmpty) 'pp. $pages.',
          if (isWeb) url,
          if (isWeb && accessed.isNotEmpty) '(Accessed $accessed).',
        ];
        return parts.join(' ').trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final arabic = widget.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final records = c.sortedRecords
        .where((r) => _text(r, 'title').isNotEmpty)
        .toList();
    if (records.isEmpty) return const SizedBox.shrink();
    final reference = records.first;

    return _SignatureCard(
      title: arabic
          ? 'المرجع كما سيُنسخ'
          : 'The reference as it will be pasted',
      trailing: Text(
        _text(reference, 'type').isEmpty ? 'book' : _text(reference, 'type'),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: p.ink.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _style,
                  isDense: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    for (var i = 0; i < _styles.length; i++)
                      DropdownMenuItem(value: i, child: Text(_styles[i])),
                  ],
                  onChanged: (v) => setState(() => _style = v ?? 0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.ink.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.ink.withValues(alpha: 0.08)),
            ),
            child: Text(
              _format(reference, _style),
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  final all = records.map((r) => _format(r, _style)).toList();
                  // IEEE numbers references by first citation, so its list keeps
                  // the record order; every other style sorts alphabetically.
                  if (_style != 4) {
                    all.sort(
                      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
                    );
                  }
                  Clipboard.setData(ClipboardData(text: all.join('\n\n')));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        arabic
                            ? 'نُسخت القائمة كاملة (${all.length})'
                            : 'Copied the whole list (${all.length})',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_all, size: 18),
                label: Text(arabic ? 'انسخ القائمة' : 'Copy list'),
              ),
              const SizedBox(width: 10),
              Text(
                arabic
                    ? '${records.length} مصدر'
                    : '${records.length} ${records.length == 1 ? 'source' : 'sources'}',
                style: TextStyle(
                  color: p.ink.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reading log: the shelf. Each book as a spine with a progress ring, so a
/// reader sees what is half-read instead of a list of rows.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final records = c.sortedRecords
        .where((r) => _text(r, 'title').isNotEmpty)
        .toList();
    if (records.isEmpty) return const SizedBox.shrink();
    return _SignatureCard(
      title: arabic ? 'رفّي' : 'My shelf',
      trailing: Text(
        arabic
            ? '${records.length} كتاب'
            : '${records.length} ${records.length == 1 ? 'book' : 'books'}',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
      ),
      child: ShaderMask(
        // Same deliberate peek as the week strip: the book at the edge fades
        // instead of ending in a hard cut.
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
          stops: [0.0, 0.90, 1.0],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: SizedBox(
          height: 132,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: records.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final r = records[i];
              final total = _num(r, 'pages').toDouble();
              final read = _num(r, 'readPages').toDouble();
              final progress = total <= 0
                  ? 0.0
                  : (read / total).clamp(0.0, 1.0);
              return Container(
                width: 92,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.06 + progress * 0.18),
                  borderRadius: BorderRadius.circular(10),
                  border: BorderDirectional(
                    start: BorderSide(color: p.primary, width: 5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _text(r, 'title'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _text(r, 'author'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: p.ink.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 5,
                              backgroundColor: p.ink.withValues(alpha: 0.08),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                p.accent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Exam countdown: one dial for the nearest exam, with the hours it still needs
/// under it. A student screenshots this and puts it on a lock screen.
class _CountdownDial extends StatelessWidget {
  const _CountdownDial({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final now = appNow();
    final exams = c.sortedRecords.where((r) {
      final d = _date(r, 'date');
      return d != null && !d.isBefore(DateTime(now.year, now.month, now.day));
    }).toList()..sort((a, b) => _date(a, 'date')!.compareTo(_date(b, 'date')!));
    if (exams.isEmpty) return const SizedBox.shrink();
    final next = exams.first;
    final date = _date(next, 'date')!;
    final days = date.difference(DateTime(now.year, now.month, now.day)).inDays;
    final hours = _num(next, 'hoursNeeded').toDouble();
    final topics = _num(next, 'topics').toDouble();
    final perTopic = topics > 0 ? hours / topics : 0.0;
    final fraction = days <= 0 ? 1.0 : (1 - (days / 60)).clamp(0.05, 1.0);

    return _SignatureCard(
      title: arabic ? 'العد التنازلي' : 'Countdown',
      trailing: Text(
        _text(next, 'subject'),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: p.ink.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CircularProgressIndicator(
                    value: fraction,
                    strokeWidth: 9,
                    backgroundColor: p.ink.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$days',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: p.primary,
                      ),
                    ),
                    Text(
                      arabic ? 'يوم' : 'days',
                      style: TextStyle(
                        fontSize: 11,
                        color: p.ink.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(next, 'title'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  arabic
                      ? '$hours ساعة على $topics موضوعاً · ${perTopic.toStringAsFixed(1)} ساعة لكل موضوع'
                      : '$hours h across $topics topics · ${perTopic.toStringAsFixed(1)} h each',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: p.ink.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: topics > 0 ? (1 - (days / 60)).clamp(0.0, 1.0) : 0,
                    minHeight: 6,
                    backgroundColor: p.ink.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(p.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vocabulary notebook: one word card, hidden meaning, three buttons that move
/// the word's strength. Review is the app's job, not a list of rows.
class _WordCard extends StatefulWidget {
  const _WordCard({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  State<_WordCard> createState() => _WordCardState();
}

class _WordCardState extends State<_WordCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final arabic = widget.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final words = c.sortedRecords
        .where((r) => _text(r, 'word').isNotEmpty)
        .toList();
    if (words.isEmpty) return const SizedBox.shrink();
    // The weakest word first: that is the one worth the next minute.
    words.sort((a, b) => _num(a, 'strength').compareTo(_num(b, 'strength')));
    final word = words.first;
    final strength = _num(word, 'strength').toInt();

    Future<void> rate(int next) async {
      final copy = Map<String, dynamic>.from(word)
        ..['strength'] = next.clamp(0, 5);
      await c.saveRecord(copy);
      if (mounted) setState(() => _revealed = false);
    }

    return _SignatureCard(
      title: arabic ? 'بطاقة اليوم' : "Today's card",
      trailing: Text(
        // A bare "2/6" beside a card reads as a position among the records.
        // It is the word's strength on a six-step scale, so it says so.
        arabic ? 'القوة ${strength + 1}/6' : 'Strength ${strength + 1}/6',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  _text(word, 'word'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: p.primary,
                  ),
                ),
                if (_text(word, 'phonetic').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _text(word, 'phonetic'),
                      style: TextStyle(
                        color: p.ink.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (!_revealed)
                  OutlinedButton(
                    onPressed: () => setState(() => _revealed = true),
                    child: Text(arabic ? 'أظهر المعنى' : 'Show the meaning'),
                  )
                else ...[
                  Text(
                    _text(word, 'meaning'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  ),
                  if (_text(word, 'example').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '“${_text(word, 'example')}”',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: p.ink.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_revealed)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => rate(strength - 1),
                    child: Text(arabic ? 'أعد' : 'Again'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => rate(strength + 1),
                    child: Text(arabic ? 'جيد' : 'Good'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => rate(strength + 2),
                    child: Text(arabic ? 'سهل' : 'Easy'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Rubric: the grid itself. Criteria down the side, four bands across, and the
/// weighted total under it. A teacher marks on the grid, not in a list.
class _RubricGrid extends StatelessWidget {
  const _RubricGrid({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final rows = c.sortedRecords
        .where((r) => _text(r, 'criterion').isNotEmpty)
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    const bands = ['1', '2', '3', '4'];
    double total = 0;
    double weightSum = 0;
    for (final r in rows) {
      final level = _num(r, 'level').toDouble().clamp(1, 4);
      final weight = _num(r, 'weight').toDouble();
      final w = weight > 0 ? weight : 1;
      total += level * w;
      weightSum += w;
    }
    final maxTotal = weightSum * 4;

    return _SignatureCard(
      title: arabic ? 'شبكة التقييم' : 'Rubric grid',
      trailing: Text(
        '${total.toStringAsFixed(1)} / ${maxTotal.toStringAsFixed(0)}',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(width: 92),
              for (final b in bands)
                Expanded(
                  child: Center(
                    child: Text(
                      b,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.ink.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      _text(r, 'criterion'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (var i = 1; i <= 4; i++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: 26,
                        decoration: BoxDecoration(
                          color: _num(r, 'level').toInt() == i
                              ? p.primary.withValues(alpha: 0.85)
                              : p.ink.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Flashcards: the stack. Cards lie on top of each other with the next review
/// under them, so a deck looks like a deck instead of a table.
class _CardStack extends StatelessWidget {
  const _CardStack({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final cards = c.sortedRecords
        .where((r) => _text(r, 'front').isNotEmpty)
        .toList();
    if (cards.isEmpty) return const SizedBox.shrink();
    final shown = cards.take(4).toList();

    return _SignatureCard(
      title: arabic ? 'المجموعة' : 'The stack',
      trailing: Text(
        arabic
            ? '${cards.length} بطاقة'
            : '${cards.length} ${cards.length == 1 ? 'card' : 'cards'}',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
      ),
      child: SizedBox(
        height: 150,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = shown.length - 1; i >= 0; i--)
              Transform.rotate(
                angle: (i - 1.5) * 0.035,
                child: Transform.translate(
                  offset: Offset(0, i * 6.0),
                  child: Container(
                    width: 240,
                    height: 118,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: i == 0 ? p.paper : p.paper.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.ink.withValues(alpha: 0.12)),
                      boxShadow: [
                        BoxShadow(
                          color: p.ink.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _text(shown[i], 'front'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (i == 0)
                          Text(
                            _text(shown[i], 'back'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.ink.withValues(alpha: 0.65),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Seating plan: the room itself. Desks laid out in rows and seats, each one
/// holding a student, with the two rules this job actually has drawn on the
/// grid as warnings: a keep-apart pair that ended up side by side, and a
/// student who needs the front sitting behind the second row.
class _RoomGrid extends StatelessWidget {
  const _RoomGrid({required this.c, required this.arabic});
  final AppController c;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final students = c.sortedRecords
        .where((r) => _text(r, 'student').isNotEmpty)
        .toList();
    if (students.isEmpty) return const SizedBox.shrink();

    var rows = 3;
    var cols = 4;
    for (final r in students) {
      final row = _num(r, 'row').toInt();
      final seat = _num(r, 'seat').toInt();
      if (row > rows) rows = row;
      if (seat > cols) cols = seat;
    }
    if (rows > 8) rows = 8;
    if (cols > 8) cols = 8;

    Map<String, dynamic>? at(int row, int seat) {
      for (final r in students) {
        if (_num(r, 'row').toInt() == row && _num(r, 'seat').toInt() == seat) {
          return r;
        }
      }
      return null;
    }

    bool frontViolation(Map<String, dynamic> r) =>
        r['front'] == true && _num(r, 'row').toInt() > 2;

    bool pairViolation(Map<String, dynamic> r) {
      final tag = _text(r, 'pair');
      if (tag.isEmpty) return false;
      final row = _num(r, 'row').toInt();
      final seat = _num(r, 'seat').toInt();
      for (final other in students) {
        if (identical(other, r)) continue;
        if (_text(other, 'pair') != tag) continue;
        final orow = _num(other, 'row').toInt();
        final oseat = _num(other, 'seat').toInt();
        final sideBySide = orow == row && (oseat - seat).abs() == 1;
        final backToBack = oseat == seat && (orow - row).abs() == 1;
        if (sideBySide || backToBack) return true;
      }
      return false;
    }

    // A warning is one thing to fix: a student in the wrong row, or one
    // keep-apart pair sitting together (not the two students in it).
    final frontCount = students.where(frontViolation).length;
    final pairTags = <String>{};
    for (final r in students) {
      if (pairViolation(r)) pairTags.add(_text(r, 'pair'));
    }
    final pairCount = pairTags.length;
    final warnings = frontCount + pairCount;

    String label(String name) {
      final parts = name.trim().split(RegExp(r'\s+'));
      return parts.isEmpty ? name : parts.first;
    }

    return _SignatureCard(
      title: arabic ? 'الغرفة' : 'The room',
      trailing: Text(
        warnings == 0
            ? (arabic ? 'لا تحذيرات' : 'No warnings')
            : (arabic
                  ? '$warnings تحذير'
                  : '$warnings ${warnings == 1 ? 'warning' : 'warnings'}'),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: warnings == 0 ? p.primary : p.accent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.spec.signature == 'roomgrid')
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: () => showSeatClassSheet(context),
                icon: const Icon(Icons.event_seat_outlined, size: 18),
                label: Text(arabic ? 'أجلس الصف' : 'Seat the class'),
              ),
            ),
          if (c.spec.signature == 'roomgrid') const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: p.ink.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              arabic ? 'السبورة' : 'Board',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
                color: p.ink.withValues(alpha: 0.65),
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var row = 1; row <= rows; row++) ...[
            Row(
              children: [
                SizedBox(
                  width: 18,
                  child: Text(
                    '$row',
                    style: TextStyle(
                      fontSize: 11,
                      color: p.ink.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                for (var seat = 1; seat <= cols; seat++) ...[
                  Expanded(
                    child: _Seat(
                      student: at(row, seat),
                      label: label,
                      warn: (r) => frontViolation(r) || pairViolation(r),
                      palette: p,
                    ),
                  ),
                  if (seat != cols) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 6),
          ],
          Text(
            warnings == 0
                ? (arabic
                      ? 'كل الأزواج مفروقة وكل من يحتاج المقدمة في الصفين الأولين.'
                      : 'Every keep-apart pair is apart, and everyone who needs the front is in the first two rows.')
                : [
                    if (pairCount > 0)
                      arabic
                          ? '$pairCount في زوج تفريق متجاور'
                          : '$pairCount in a keep-apart pair, seated together',
                    if (frontCount > 0)
                      arabic
                          ? '$frontCount يحتاج المقدمة في صف متأخر'
                          : '$frontCount who need the front, seated past row two',
                    arabic
                        ? 'افتح الفصل لتعديل المقعد.'
                        : 'Open Classes to move a seat.',
                  ].join(arabic ? '، ' : '. '),
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: p.ink.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat({
    required this.student,
    required this.label,
    required this.warn,
    required this.palette,
  });
  final Map<String, dynamic>? student;
  final String Function(String) label;
  final bool Function(Map<String, dynamic>) warn;
  final Palette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final s = student;
    if (s == null) {
      return Container(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.ink.withValues(alpha: 0.08)),
        ),
      );
    }
    final flagged = warn(s);
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: flagged
            ? p.accent.withValues(alpha: 0.16)
            : p.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: flagged ? p.accent : p.primary.withValues(alpha: 0.35),
          width: flagged ? 1.6 : 1,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            label('${s['student']}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: flagged ? p.accent : p.primary,
            ),
          ),
        ),
      ),
    );
  }
}
