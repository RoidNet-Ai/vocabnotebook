import '../core/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/ads/banner_ad_bar.dart';
import '../core/theme.dart';
import '../data/store.dart';
import 'paywall.dart';
import 'record_editor.dart';
import 'record_view.dart';
import 'library_page.dart';
import 'records_page.dart';
import 'signature.dart';
import 'tools_page.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.strings;
    final theme = Theme.of(context);
    final p = Palette.of(c.spec, theme.brightness);
    final arabic = c.arabic;
    final records = c.sortedRecords;
    final upcoming = c.upcoming(days: 45);
    // A record dated today is both "upcoming" and "recent"; showing it under
    // both headings reads as a duplicate, so the recent list skips anything the
    // upcoming list already shows.
    final upcomingIds = upcoming.map((r) => r['id']).toSet();
    // "Coming up" over rows dated today is a mislabel: a register taken this
    // morning is not upcoming. The heading follows the rows.
    final nowDay = Clock.now();
    final todayOnly =
        upcoming.isNotEmpty &&
        upcoming.every((r) {
          final d = parseDate(r[c.spec.record.dateField]);
          return d != null &&
              d.year == nowDay.year &&
              d.month == nowDay.month &&
              d.day == nowDay.day;
        });
    final listLabel = todayOnly ? s.t('homeToday') : s.t('homeUpcoming');
    // A counter beside a list measures the set the list shows. Capping the list
    // at three while the card says six hides records behind nothing tappable,
    // so the cap is labelled and the rest are one tap away.
    final recentAll = records
        .where((r) => !upcomingIds.contains(r['id']))
        .toList();
    final recent = recentAll.take(3).toList();
    final recentCapped = recentAll.length > recent.length;
    final totalTasks = c.content.taskCount;
    final doneTasks = c.totalDone;
    final variant = c.spec.homeVariant;
    // Money totals only belong on a screen whose amount field is money. An
    // attendance register or a reading log has a number, not a currency, and a
    // "$7 this month" card on it is a defect a screenshot shows immediately.
    final amountField = c.spec.fields
        .where((f) => f.id == c.spec.record.amountField)
        .toList();
    final hasMoney = amountField.isNotEmpty && amountField.first.isMoney;
    // A week counter needs a real date. Citation's date field is a publication
    // year, so "0 This week" beside three listed sources is a claim with no
    // meaning; the card only appears where the record carries a day.
    final dateSpec = c.spec.field(c.spec.record.dateField);
    final hasRealDate = dateSpec != null && dateSpec.type == 'date';

    Future<void> addRecord() async {
      if (c.atFreeLimit) {
        await showPaywall(context);
        return;
      }
      if (!context.mounted) return;
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const RecordEditorPage()));
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: addRecord,
        tooltip: s.t('addRecord'),
        backgroundColor: p.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 168),
              children: [
                PageHeader(title: c.spec.name(arabic)),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: Text(
                    c.spec.tagline(arabic),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 16),
                if (c.spec.extraStores.isNotEmpty) TodayLine(controller: c),
                if (signatureBlock(c, context) case final block?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: block,
                  ),
                // A merged app holds more than one tool, so home says what each
                // one holds right now: the seats and the warnings, the criteria
                // and the mark they add to. The teacher's day is the list under
                // this, and the tools are one line each, not a second app each.
                if (c.spec.extraStores.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ToolStrip(controller: c),
                  ),
                // Content and calculators are shipped by the app, so home has
                // to lead to them. A screen with no route is content nobody can
                // read: an app carried a library of chapters and no tab or card
                // opened it. Each entry appears only when the app carries that
                // content, and never when a tab already opens the same page.
                if (c.content.chapters.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _HomeLink(
                      icon: Icons.menu_book_outlined,
                      title: s.t('tabLibrary'),
                      subtitle: s.tn('itemsCount', c.content.itemCount),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LibraryPage(),
                        ),
                      ),
                    ),
                  ),
                if (c.spec.tools.isNotEmpty &&
                    !c.spec.tabs.any((t) => t.id == 'tools'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _HomeLink(
                      icon: Icons.calculate_outlined,
                      title: s.t('toolsTitle'),
                      subtitle: s.t('toolsIntro'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ToolsPage(),
                        ),
                      ),
                    ),
                  ),
                if (variant == 'counter')
                  SectionCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 74,
                          height: 74,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: totalTasks == 0
                                    ? 0
                                    : doneTasks / totalTasks,
                                strokeWidth: 7,
                                backgroundColor: p.cardDeep,
                                color: p.primary,
                              ),
                              Text(
                                '$doneTasks',
                                style: theme.textTheme.titleMedium,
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
                                s.t('homeProgress'),
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.t('homeTasksDone', {
                                  'done': '$doneTasks',
                                  'total': '$totalTasks',
                                }),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SectionCard(
                        child: hasMoney
                            ? Figure(
                                value: formatAmount(
                                  c.totalThisMonth(),
                                  c.currency,
                                ),
                                label: s.t('homeThisMonth'),
                                size: 24,
                              )
                            : Figure(
                                value: '${records.length}',
                                // While the rows are the spec's examples, the
                                // label must not claim they are the user's.
                                label: c.examplesActive
                                    ? s.t('exampleRecords')
                                    : s.t('yourRecords'),
                                size: 26,
                              ),
                      ),
                    ),
                    if (hasRealDate) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: SectionCard(
                          child: Figure(
                            value: '${c.countThisWeek()}',
                            label: s.t('homeThisWeek'),
                            color: c.countThisWeek() > 0 ? p.accent : null,
                            size: 26,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                if (upcoming.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          listLabel,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RecordsPage(),
                          ),
                        ),
                        child: Text(s.t('homeSeeAll')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (final record in upcoming.take(4))
                          RecordTile(
                            record: record,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    RecordEditorPage(record: record),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                // One list on the home screen: when today already has its own
                // list, a second list underneath repeats the same screen.
                if ((recent.isNotEmpty && !(listLabel == s.t('homeToday') && upcoming.isNotEmpty)) ||
                    records.isEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t('homeRecent'),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      if (recentCapped) ...[
                        Text(
                          '${recent.length} ${s.t('of')} ${recentAll.length}',
                          style: theme.textTheme.bodySmall,
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const RecordsPage(),
                            ),
                          ),
                          child: Text(s.t('homeSeeAll')),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (recent.isEmpty)
                    SectionCard(
                      child: EmptyState(
                        title: s.t('homeEmptyTitle'),
                        body: s.t('homeEmptyBody'),
                        icon: Icons.edit_note,
                        action: FilledButton(
                          onPressed: addRecord,
                          child: Text(s.t('homeAdd')),
                        ),
                      ),
                    )
                  else
                    SectionCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (final record in recent)
                            RecordTile(
                              record: record,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      RecordEditorPage(record: record),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
                // The card names the Library. If this app's own bar calls that
                // surface something else, or has none, the card points nowhere.
                if (c.spec.tabs.any(
                  (t) => t.id == 'library' && t.labelEn == 'Library',
                )) ...[
                  const SizedBox(height: 20),
                  SectionCard(
                    title: s.t('homeProgress'),
                    trailing: Text(
                      s.t('homeTasksDone', {
                        'done': '$doneTasks',
                        'total': '$totalTasks',
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProgressLine(
                          value: totalTasks == 0 ? 0 : doneTasks / totalTasks,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          s.t('inLibrary'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const BannerAdBar(),
        ],
      ),
    );
  }
}

/// One line on home that opens a screen the app ships but no tab carries.
class _HomeLink extends StatelessWidget {
  const _HomeLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(AppScope.of(context).spec, theme.brightness);
    return SectionCard(
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: p.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: p.inkSoft),
          ],
        ),
      ),
    );
  }
}
