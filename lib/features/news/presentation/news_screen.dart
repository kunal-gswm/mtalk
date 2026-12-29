import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';

enum NewsFeedFilter { all, officialFilings, marketNews }

class FeedEntry {
  const FeedEntry({
    required this.title,
    required this.sourceLabel,
    required this.dateLabel,
    required this.isOfficial,
    this.subtitle,
  });

  final String title;
  final String sourceLabel;
  final String dateLabel;
  final bool isOfficial;
  final String? subtitle;
}

final newsFeedProvider = FutureProvider<List<FeedEntry>>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final events =
      await (db.select(db.corporateEvents)
            ..orderBy([(t) => OrderingTerm.desc(t.eventDate)])
            ..limit(30))
          .get();
  final articles =
      await (db.select(db.newsArticles)
            ..orderBy([(t) => OrderingTerm.desc(t.publishedAt)])
            ..limit(30))
          .get();

  final entries = <FeedEntry>[
    for (final e in events)
      FeedEntry(
        title: e.headline,
        sourceLabel: e.source,
        dateLabel: e.eventDate,
        isOfficial: true,
        subtitle: e.eventType,
      ),
    for (final a in articles)
      FeedEntry(
        title: a.title,
        sourceLabel: a.publisher,
        dateLabel: a.publishedAt.toIso8601String().split('T').first,
        isOfficial: false,
        subtitle: a.category,
      ),
  ]..sort((a, b) => b.dateLabel.compareTo(a.dateLabel));

  return entries;
});

class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  NewsFeedFilter _filter = NewsFeedFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final asyncFeed = ref.watch(newsFeedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('News & Filings'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            color: AppColors.borderSubtle.withValues(alpha: 0.5),
            height: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search headlines or publishers...',
                hintStyle: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textMuted,
                  size: 18,
                ),
                filled: true,
                fillColor: AppColors.secondarySurface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final (f, label) in const [
                  (NewsFeedFilter.all, 'All'),
                  (NewsFeedFilter.officialFilings, 'Official Filings'),
                  (NewsFeedFilter.marketNews, 'Market News'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == f,
                    selectedColor: AppColors.accent,
                    backgroundColor: AppColors.secondarySurface,
                    labelStyle: TextStyle(
                      color: _filter == f
                          ? const Color(0xFF1B1B22)
                          : AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            asyncFeed.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(color: AppColors.accent),
                ),
              ),
              error: (err, _) => StateMessageCard(
                icon: Icons.error_outline_rounded,
                title: 'Failed to Load Feed',
                message: DataErrorDiagnostic.fromError(
                  err,
                  source: 'local_database',
                  operation: 'news and disclosures',
                ).userMessage,
                accentColor: AppColors.negative,
              ),
              data: (entries) {
                final filtered = entries.where((e) {
                  if (_filter == NewsFeedFilter.officialFilings &&
                      !e.isOfficial) {
                    return false;
                  }
                  if (_filter == NewsFeedFilter.marketNews && e.isOfficial) {
                    return false;
                  }
                  if (_query.isNotEmpty &&
                      !e.title.toLowerCase().contains(_query) &&
                      !e.sourceLabel.toLowerCase().contains(_query)) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const StateMessageCard(
                    icon: Icons.article_outlined,
                    title: 'No News or Filings Stored',
                    message:
                        'Official exchange announcements and public RSS news '
                        'metadata will appear here once synced.',
                  );
                }

                return Column(
                  children: [
                    for (final item in filtered) ...[
                      NeomorphicSurface(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusPill(
                                  label: item.isOfficial
                                      ? 'EXCHANGE DISCLOSURE'
                                      : 'RSS NEWS',
                                  color: item.isOfficial
                                      ? AppColors.positive
                                      : AppColors.accent,
                                ),
                                const Spacer(),
                                Text(
                                  item.dateLabel,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.title,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.sourceLabel,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
