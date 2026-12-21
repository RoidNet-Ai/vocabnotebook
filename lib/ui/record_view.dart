import '../core/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/store.dart';

String recordTitle(AppController c, Map<String, dynamic> record) {
  final field = c.spec.record.titleField;
  final value = '${record[field] ?? ''}'.trim();
  if (value.isNotEmpty) return value;
  for (final f in c.spec.fields) {
    if (f.type == 'text' || f.type == 'choice') {
      final candidate = '${record[f.id] ?? ''}'.trim();
      if (candidate.isNotEmpty) {
        if (f.isChoice) {
          for (final option in f.options) {
            if (option.id == candidate) return option.label(c.arabic);
          }
        }
        return candidate;
      }
    }
  }
  return c.spec.record.one(c.arabic);
}

String recordSubtitle(AppController c, Map<String, dynamic> record) {
  final parts = <String>[];
  final date = parseDate(record[c.spec.record.dateField]);
  if (date != null) parts.add(formatDate(date, c.arabic));
  final groupField = c.spec.record.groupField;
  if (groupField.isNotEmpty) {
    final group = '${record[groupField] ?? ''}'.trim();
    if (group.isNotEmpty) parts.add(group);
  }
  return parts.join(' · ');
}

/// How far a dated record is from today, in the words the app uses.
String dueLabel(AppController c, Map<String, dynamic> record) {
  final date = parseDate(record[c.spec.record.dateField]);
  if (date == null) return '';
  final s = c.strings;
  final now = Clock.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = day.difference(today).inDays;
  if (diff < 0) return s.t('overdue');
  if (diff == 0) return s.t('today');
  if (diff == 1) return s.t('tomorrow');
  return s.tn('dueIn', diff);
}

IconData _defaultIcon(bool done) =>
    done ? Icons.check_circle : Icons.description_outlined;

IconData _badgeIcon(String value) => switch (value) {
      'present' => Icons.check_circle,
      'late' => Icons.schedule,
      'absent' => Icons.cancel,
      'excused' => Icons.info,
      _ => Icons.circle_outlined,
    };

String _badgeLabel(AppController c, String field, String value) {
  if (field.isEmpty || value.isEmpty) return '';
  final spec = c.spec.fields.where((f) => f.id == field).toList();
  if (spec.isEmpty) return value;
  for (final o in spec.first.options) {
    if (o.id == value) return o.label(c.arabic);
  }
  return value;
}

String _amountText(AppController c, Map<String, dynamic> record, num amount) {
  final outOf = record['outOf'];
  if (outOf is num && outOf > 0) return '$amount / $outOf';
  return '$amount';
}

String _amountUnit(AppController c) {
  final field = c.spec.fields.where((f) => f.id == c.spec.record.amountField).toList();
  if (field.isEmpty) return '';
  final f = field.first;
  final unit = f.unit(c.arabic);
  if (unit.isNotEmpty) return unit;
  return f.label(c.arabic);
}

class RecordTile extends StatelessWidget {
  const RecordTile({
    super.key,
    required this.record,
    required this.onTap,
    this.showAmount = true,
  });

  final Map<String, dynamic> record;
  final VoidCallback onTap;
  final bool showAmount;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final subtitle = recordSubtitle(c, record);
    final amount = c.amountOf(record);
    final hasAmount = c.spec.record.amountField.isNotEmpty &&
        record[c.spec.record.amountField] != null;
    final done = c.isDone(record);
    final badgeField = c.spec.record.badgeField;
    final badge = badgeField.isEmpty ? '' : '${record[badgeField] ?? ''}';
    final badgeLabel = _badgeLabel(c, badgeField, badge);
    final badgeIcon = _badgeIcon(badge);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: done ? p.primarySoft : p.cardDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                badge.isEmpty ? _defaultIcon(done) : badgeIcon,
                size: 20,
                color: badge.isEmpty
                    ? (done ? p.primary : p.inkSoft)
                    : p.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recordTitle(c, record),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (badge.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(badgeLabel,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ] else if (showAmount && hasAmount) ...[
              const SizedBox(width: 8),
              // A number on a row has to say what it counts: "7 min late", not
              // "7" beside an icon nobody can read.
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.spec.fields.any((f) => f.id == c.spec.record.amountField && f.isMoney)
                        ? formatAmount(amount, c.currency)
                        : _amountText(c, record, amount),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (_amountUnit(c).isNotEmpty)
                    Text(_amountUnit(c), style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
