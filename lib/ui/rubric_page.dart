import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';

/// The marking tool: the criteria, a level for each, and the weighted total
/// with the arithmetic that produced it on the same screen.
///
/// A mark a teacher has to defend cannot be a number with no working beside it,
/// so the total here is always printed as its own sum: each criterion's level
/// times its weight, added up, over the same weights at the top level.
class RubricPage extends StatelessWidget {
  const RubricPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final arabic = c.arabic;
    ExtraStoreSpec? store;
    for (final s in c.spec.extraStores) {
      if (s.screen == 'rubric') store = s;
    }
    if (store == null) {
      return Scaffold(
        body: Center(
          child: Text(arabic ? 'لا يوجد سلّم تقييم في هذا التطبيق' : 'No rubric in this app'),
        ),
      );
    }
    final rows = c
        .extraRecordsOf(store.id)
        .where((r) => '${r['criterion'] ?? ''}'.trim().isNotEmpty)
        .toList();

    var weighted = 0.0;
    var weightSum = 0.0;
    final terms = <String>[];
    for (final r in rows) {
      final level = _num(r['level']).clamp(1, 4).toDouble();
      final weight = _num(r['weight']);
      final w = weight > 0 ? weight : 0.0;
      weighted += level * w;
      weightSum += w;
      terms.add('${_trim(level)}×${_trim(w)}');
    }
    final maxTotal = weightSum * 4;
    final percent = maxTotal <= 0 ? 0.0 : weighted / maxTotal * 100;

    return Scaffold(
      appBar: AppBar(title: Text(arabic ? store.record.many(true) : store.record.many(false))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        arabic ? 'المجموع الموزون' : 'Weighted total',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      arabic
                          ? '${_trim(weighted)} من ${_trim(maxTotal)}'
                          : '${_trim(weighted)} / ${_trim(maxTotal)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  arabic
                      ? '${rows.length} معايير · مجموع الأوزان ${_trim(weightSum)}٪'
                      : '${rows.length} ${rows.length == 1 ? 'criterion' : 'criteria'} · weights add to ${_trim(weightSum)}%',
                  style: TextStyle(fontSize: 11, color: p.ink.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    rows.isEmpty
                        ? (arabic ? 'لا معايير بعد' : 'No criteria yet')
                        : '${terms.join(' + ')} = ${_trim(weighted)}',
                    textAlign: TextAlign.start,
                    style: TextStyle(fontSize: 12, color: p.ink.withValues(alpha: 0.7)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  arabic
                      ? '${_trim(weighted)} من ${_trim(maxTotal)}، أي ${percent.toStringAsFixed(1)}٪'
                      : '${percent.toStringAsFixed(1)}% - ${_trim(weighted)} of ${_trim(maxTotal)}',
                  style: TextStyle(fontSize: 11, color: p.ink.withValues(alpha: 0.55)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final r in rows) ...[
            _CriterionRow(store: store, record: r, arabic: arabic),
            const SizedBox(height: 10),
          ],
          Text(
            arabic
                ? 'العدّ يقيس المعايير المعروضة. ولكل وزن أربعة مستويات، فالدرجة القصوى هي مجموع الأوزان مضروباً في أربعة.'
                : 'The count measures the criteria shown. Each weight has four levels, so the top mark is the weights added up, times four.',
            style: TextStyle(fontSize: 11, height: 1.4, color: p.ink.withValues(alpha: 0.5)),
          ),
        ],
      ),
    );
  }
}

num _num(Object? v) {
  if (v is num) return v;
  return num.tryParse('${v ?? ''}'.trim()) ?? 0;
}

String _trim(num v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _CriterionRow extends StatelessWidget {
  const _CriterionRow({required this.store, required this.record, required this.arabic});

  final ExtraStoreSpec store;
  final Map<String, dynamic> record;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final level = _num(record['level']).clamp(1, 4).toInt();
    final weight = _num(record['weight']);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: p.ink.withValues(alpha: 0.12)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${record['criterion']}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                arabic ? '$weight٪' : '$weight%',
                style: TextStyle(fontSize: 12, color: p.ink.withValues(alpha: 0.6)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var band = 1; band <= 4; band++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text('$band'),
                    selected: level == band,
                    onSelected: (_) async {
                      final next = Map<String, dynamic>.from(record);
                      next['level'] = band;
                      await c.saveExtra(store.id, next);
                    },
                  ),
                ),
              const Spacer(),
              Text(
                _trim(_num(record['level']).clamp(1, 4) * weight),
                style: TextStyle(fontWeight: FontWeight.w800, color: p.primary),
              ),
            ],
          ),
          if ('${record['band1'] ?? ''}'.trim().isNotEmpty ||
              '${record['band4'] ?? ''}'.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              arabic
                  ? 'المستوى 1: ${record['band1'] ?? ''}   ·   المستوى 4: ${record['band4'] ?? ''}'
                  : '1: ${record['band1'] ?? ''}   ·   4: ${record['band4'] ?? ''}',
              style: TextStyle(fontSize: 11, height: 1.35, color: p.ink.withValues(alpha: 0.55)),
            ),
          ],
        ],
      ),
    );
  }
}
