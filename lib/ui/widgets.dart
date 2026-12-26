import '../core/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../data/spec.dart';
import '../data/store.dart';

AppSpec _specOf(BuildContext context) => AppScope.of(context).spec;

/// Shared page pieces, so every screen keeps the same rhythm: a small label,
/// a heading, a line of plain text, then cards.

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    this.kicker = '',
    required this.title,
    this.trailing,
  });
  final String kicker;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kicker.isNotEmpty)
                Text(
                  kicker.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: p.primary,
                    letterSpacing: 1.1,
                  ),
                ),
              if (kicker.isNotEmpty) const SizedBox(height: 6),
              // The title scales down rather than breaking: a single Arabic word has no
              // space to wrap at, and Flutter breaks it between letters instead.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(title, style: theme.textTheme.headlineMedium),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(title!, style: theme.textTheme.titleMedium),
                    ),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 12),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// A number that matters, with its label under it.
class Figure extends StatelessWidget {
  const Figure({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.size = 26,
  });

  final String value;
  final String label;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    // A figure can carry a unit in either language, so the display face has to
    // follow the language and keep a fallback, or an Arabic unit draws as boxes.
    final arabic = AppScope.of(context).arabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppType.displayFamily(arabic),
            fontFamilyFallback: AppType.fallbackFor(arabic),
            fontSize: size,
            fontWeight: AppType.displayWeight(arabic),
            height: 1.1,
            color: color ?? p.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class FactRow extends StatelessWidget {
  const FactRow({super.key, required this.label, required this.value, this.onTap});
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(color: p.inkSoft),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(color: p.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum PillTone { neutral, primary, accent, quiet }

class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, this.tone = PillTone.neutral});
  final String text;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    final (bg, fg) = switch (tone) {
      PillTone.primary => (p.primarySoft, p.primary),
      PillTone.accent => (p.accentSoft, p.accent),
      PillTone.quiet => (p.cardDeep, p.inkSoft),
      PillTone.neutral => (p.cardDeep, p.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelMedium?.copyWith(color: fg, letterSpacing: 0.2),
      ),
    );
  }
}

/// The empty state every list uses, so "nothing here" never looks broken.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.icon,
    this.action,
  });
  final String title;
  final String body;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 38, color: p.inkSoft),
            const SizedBox(height: 12),
          ],
          Text(title,
              style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 18),
            action!,
          ],
        ],
      ),
    );
  }
}

/// A thin progress line, used by the checklist and by the free-tier meter.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value, this.height = 8});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(_specOf(context), theme.brightness);
    final clamped = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Stack(
        children: [
          Container(height: height, color: p.cardDeep),
          FractionallySizedBox(
            widthFactor: clamped,
            child: Container(height: height, color: p.primary),
          ),
        ],
      ),
    );
  }
}

/// One line per tool a merged app holds, each with the figure that tool is
/// opened for. The numbers are computed from the same rows the tool's own
/// screen shows, so the strip can never claim something the screen contradicts.
class ToolStrip extends StatelessWidget {
  const ToolStrip({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final arabic = c.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final lines = <Widget>[];
    for (final store in c.spec.extraStores) {
      final rows = c.extraRecordsOf(store.id);
      String value;
      String label;
      if (store.screen == 'grid') {
        final seated = rows.where((r) => '${r['student'] ?? ''}'.trim().isNotEmpty).toList();
        var warnings = 0;
        for (final r in seated) {
          if (r['front'] == true && _stripInt(r['row']) > 2) warnings++;
        }
        final tags = <String>{};
        for (final r in seated) {
          final tag = '${r['pair'] ?? ''}'.trim();
          if (tag.isEmpty) continue;
          for (final o in seated) {
            if (identical(o, r)) continue;
            if ('${o['pair'] ?? ''}'.trim() != tag) continue;
            final side = _stripInt(o['row']) == _stripInt(r['row']) &&
                (_stripInt(o['seat']) - _stripInt(r['seat'])).abs() == 1;
            final back = _stripInt(o['seat']) == _stripInt(r['seat']) &&
                (_stripInt(o['row']) - _stripInt(r['row'])).abs() == 1;
            if (side || back) {
              tags.add(tag);
              break;
            }
          }
        }
        warnings += tags.length;
        // The figure and its unit are one phrase, so it reads "8 seated ·
        // 1 warning" rather than a number with a stray word after it.
        label = '';
        final seatedText = arabic ? '${seated.length} في مقاعدهم' : '${seated.length} seated';
        final warnText = arabic
            ? (warnings == 1 ? 'تحذير واحد' : '$warnings تحذيرات')
            : '$warnings ${warnings == 1 ? 'warning' : 'warnings'}';
        value = warnings == 0 ? seatedText : '$seatedText · $warnText';
      } else if (store.screen == 'rubric') {
        final criteria = rows.where((r) => '${r['criterion'] ?? ''}'.trim().isNotEmpty).toList();
        var weighted = 0.0;
        var weightSum = 0.0;
        for (final r in criteria) {
          final level = _stripNum(r['level']).clamp(1, 4).toDouble();
          final w = _stripNum(r['weight']);
          weighted += level * w;
          weightSum += w;
        }
        final max = weightSum * 4;
        label = arabic ? '' : 'of the mark';
        value = arabic
            ? '${_stripTrim(weighted)} من ${_stripTrim(max)}'
            : '${_stripTrim(weighted)} / ${_stripTrim(max)}';
      } else {
        label = '';
        value = '${rows.length}';
      }
      lines.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  arabic ? store.record.many(true) : store.record.many(false),
                  style: TextStyle(fontSize: 12, color: p.ink.withValues(alpha: 0.7)),
                ),
              ),
              Text(
                value,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.primary),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: p.ink.withValues(alpha: 0.5)),
              ),
            ],
          ),
        ),
      );
    }
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            arabic ? 'أدواتك' : 'Your tools',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...lines,
        ],
      ),
    );
  }
}

int _stripInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}'.trim()) ?? 0;
}

num _stripNum(Object? v) {
  if (v is num) return v;
  return num.tryParse('${v ?? ''}'.trim()) ?? 0;
}

String _stripTrim(num v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// The line a teacher opens the app for: what is on today, and how long it
/// runs. It exists only in an app that holds more than one tool, where home has
/// to say what today looks like before it offers three separate surfaces.
class TodayLine extends StatelessWidget {
  const TodayLine({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final arabic = c.arabic;
    final p = Palette.of(c.spec, Theme.of(context).brightness);
    final now = Clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateField = c.spec.record.dateField;
    final amountField = c.spec.record.amountField;
    final todays = c.records.where((r) {
      final d = parseDate(r[dateField]);
      return d != null && DateTime(d.year, d.month, d.day) == today;
    }).toList();
    num minutes = 0;
    if (amountField.isNotEmpty) {
      for (final r in todays) {
        final v = r[amountField];
        if (v is num) {
          minutes += v;
        } else {
          final parsed = num.tryParse('${v ?? ''}'.trim());
          if (parsed != null) minutes += parsed;
        }
      }
    }
    final lessons = arabic
        ? '${todays.length} ${todays.length == 1 ? 'درس' : 'دروس'}'
        : '${todays.length} ${todays.length == 1 ? 'lesson' : 'lessons'}';
    final span = minutes == 0
        ? ''
        : (arabic ? ' · $minutes دقيقة' : ' · $minutes minutes');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.today_outlined, size: 18, color: p.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              todays.isEmpty
                  ? (arabic ? 'لا شيء في جدول اليوم' : 'Nothing on today')
                  : (arabic ? 'اليوم: $lessons$span' : 'Today: $lessons$span'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
