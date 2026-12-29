import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/investment_thesis_repository.dart';
import '../../../data/repositories/watchlist_repository.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';

final watchlistRepositoryProvider = Provider<WatchlistRepository>(
  (ref) => WatchlistRepository(ref.watch(appDatabaseProvider)),
);

final investmentThesisRepositoryProvider = Provider<InvestmentThesisRepository>(
  (ref) => InvestmentThesisRepository(ref.watch(appDatabaseProvider)),
);

final savedThesesProvider =
    FutureProvider.family<
      List<ThesisView>,
      ({String query, ThesisStatus? status})
    >(
      (ref, args) => ref
          .watch(investmentThesisRepositoryProvider)
          .listTheses(query: args.query, statusFilter: args.status),
    );

final watchlistsProvider = FutureProvider<List<WatchlistView>>(
  (ref) => ref.watch(watchlistRepositoryProvider).loadWatchlists(),
);

final savedNotesProvider = FutureProvider.family<List<dynamic>, String>(
  (ref, query) =>
      ref.watch(watchlistRepositoryProvider).loadNotes(query: query),
);

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  String _noteQuery = '';
  String _thesisQuery = '';
  ThesisStatus? _thesisStatusFilter;

  Future<void> _createThesis() async {
    final db = ref.read(appDatabaseProvider);
    final equities = await db.select(db.instruments).get();
    final eqList = equities.where((i) => i.instrumentType == 'EQUITY').toList()
      ..sort((a, b) => a.symbol.compareTo(b.symbol));
    if (!mounted) return;
    if (eqList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No stored equities yet. Sync market data first.'),
        ),
      );
      return;
    }

    int instId = eqList.first.id;
    final titleCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();
    final driversCtrl = TextEditingController();
    final risksCtrl = TextEditingController();
    final invalidCtrl = TextEditingController();
    final reviewCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: const Text(
            'New Investment Thesis',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: instId,
                  dropdownColor: AppColors.elevatedSurface,
                  decoration: const InputDecoration(labelText: 'Company'),
                  items: [
                    for (final e in eqList)
                      DropdownMenuItem(value: e.id, child: Text(e.symbol)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => instId = v);
                  },
                ),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Summary'),
                ),
                TextField(
                  controller: driversCtrl,
                  decoration: const InputDecoration(labelText: 'Key Drivers'),
                ),
                TextField(
                  controller: risksCtrl,
                  decoration: const InputDecoration(labelText: 'Key Risks'),
                ),
                TextField(
                  controller: invalidCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Invalidation Criteria',
                  ),
                ),
                TextField(
                  controller: reviewCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Next Review (YYYY-MM-DD)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Create',
                style: TextStyle(color: AppColors.accent),
              ),
            ),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await ref
          .read(investmentThesisRepositoryProvider)
          .createThesis(
            instrumentId: instId,
            title: titleCtrl.text,
            summary: summaryCtrl.text,
            keyDrivers: driversCtrl.text,
            keyRisks: risksCtrl.text,
            invalidationCriteria: invalidCtrl.text,
            nextReviewDate: reviewCtrl.text.trim().isEmpty
                ? null
                : reviewCtrl.text.trim(),
          );
      ref.invalidate(savedThesesProvider);
    }
  }

  Future<void> _openThesisDetail(ThesisView th) async {
    final titleCtrl = TextEditingController(text: th.title);
    final summaryCtrl = TextEditingController(text: th.summary);
    final driversCtrl = TextEditingController(text: th.keyDrivers);
    final risksCtrl = TextEditingController(text: th.keyRisks);
    final invalidCtrl = TextEditingController(text: th.invalidationCriteria);
    final reviewCtrl = TextEditingController(text: th.nextReviewDate ?? '');
    final noteCtrl = TextEditingController();
    ThesisStatus selectedStatus = th.status;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: Text(
            '${th.symbol} · Thesis',
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<ThesisStatus>(
                  initialValue: selectedStatus,
                  dropdownColor: AppColors.elevatedSurface,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final s in ThesisStatus.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => selectedStatus = v);
                  },
                ),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Summary'),
                ),
                TextField(
                  controller: driversCtrl,
                  decoration: const InputDecoration(labelText: 'Key Drivers'),
                ),
                TextField(
                  controller: risksCtrl,
                  decoration: const InputDecoration(labelText: 'Key Risks'),
                ),
                TextField(
                  controller: invalidCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Invalidation Criteria',
                  ),
                ),
                TextField(
                  controller: reviewCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Next Review (YYYY-MM-DD)',
                  ),
                ),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Update / Change Note',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'HISTORY',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                for (final u in th.updates)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '• ${u.content}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('delete'),
              child: const Text(
                'Delete',
                style: TextStyle(color: AppColors.negative),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('save'),
              child: const Text(
                'Save',
                style: TextStyle(color: AppColors.accent),
              ),
            ),
          ],
        ),
      ),
    );

    final repo = ref.read(investmentThesisRepositoryProvider);
    if (action == 'delete') {
      await repo.deleteThesis(th.id);
      ref.invalidate(savedThesesProvider);
    } else if (action == 'save') {
      await repo.editThesis(
        thesisId: th.id,
        title: titleCtrl.text,
        summary: summaryCtrl.text,
        keyDrivers: driversCtrl.text,
        keyRisks: risksCtrl.text,
        invalidationCriteria: invalidCtrl.text,
        nextReviewDate: reviewCtrl.text.trim().isEmpty
            ? null
            : reviewCtrl.text.trim(),
        editNote: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
      );
      if (selectedStatus != th.status) {
        await repo.updateStatus(
          thesisId: th.id,
          newStatus: selectedStatus,
          reason: noteCtrl.text.trim(),
        );
      }
      ref.invalidate(savedThesesProvider);
    }
  }

  Future<void> _createWatchlist() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.elevatedSurface,
        title: const Text(
          'New Watchlist',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Watchlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Create',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref.read(watchlistRepositoryProvider).createWatchlist(ctrl.text);
      ref.invalidate(watchlistsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncLists = ref.watch(watchlistsProvider);
    final asyncTheses = ref.watch(
      savedThesesProvider((query: _thesisQuery, status: _thesisStatusFilter)),
    );
    final asyncNotes = ref.watch(savedNotesProvider(_noteQuery));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved'),
        actions: [
          IconButton(
            tooltip: 'Research Portfolios',
            icon: const Icon(
              Icons.pie_chart_outline_rounded,
              color: AppColors.accent,
            ),
            onPressed: () => context.push('/portfolio'),
          ),
          IconButton(
            tooltip: 'New Watchlist',
            icon: const Icon(Icons.add_rounded, color: AppColors.accent),
            onPressed: _createWatchlist,
          ),
        ],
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
            const Text(
              'WATCHLISTS',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(height: 10),
            asyncLists.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              ),
              error: (err, _) => StateMessageCard(
                icon: Icons.error_outline_rounded,
                title: 'Watchlist Error',
                message: DataErrorDiagnostic.fromError(
                  err,
                  source: 'local_database',
                  operation: 'watchlists',
                ).userMessage,
                accentColor: AppColors.negative,
              ),
              data: (lists) {
                if (lists.isEmpty) {
                  return const StateMessageCard(
                    icon: Icons.bookmark_border_rounded,
                    title: 'No Watchlists Created',
                    message:
                        'Tap + to create a local offline watchlist stored in SQLite.',
                  );
                }
                return Column(
                  children: [
                    for (final wl in lists) ...[
                      NeomorphicSurface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${wl.name} (${wl.items.length})',
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppColors.textMuted,
                                  ),
                                  onPressed: () async {
                                    await ref
                                        .read(watchlistRepositoryProvider)
                                        .deleteWatchlist(wl.id);
                                    ref.invalidate(watchlistsProvider);
                                  },
                                ),
                              ],
                            ),
                            for (final item in wl.items)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  '${item.symbol} · ${item.companyName}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12.5,
                                  ),
                                ),
                                trailing: Text(
                                  FinanceFormat.number(item.latestClose) ?? '—',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: () =>
                                    context.push('/company/${item.symbol}'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'INVESTMENT THESES',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _createThesis,
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppColors.accent,
                  ),
                  label: const Text(
                    'New',
                    style: TextStyle(color: AppColors.accent, fontSize: 11.5),
                  ),
                ),
              ],
            ),
            TextField(
              onChanged: (v) => setState(() => _thesisQuery = v),
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search theses by symbol or title...',
                hintStyle: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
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
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All', style: TextStyle(fontSize: 11)),
                    selected: _thesisStatusFilter == null,
                    onSelected: (_) =>
                        setState(() => _thesisStatusFilter = null),
                  ),
                  for (final s in ThesisStatus.values) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(
                        s.label,
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _thesisStatusFilter == s,
                      onSelected: (_) =>
                          setState(() => _thesisStatusFilter = s),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            asyncTheses.when(
              loading: () => const SizedBox.shrink(),
              error: (err, _) => Text(
                DataErrorDiagnostic.fromError(
                  err,
                  source: 'local_database',
                  operation: 'saved records',
                ).userMessage,
                style: const TextStyle(color: AppColors.negative, fontSize: 12),
              ),
              data: (theses) {
                if (theses.isEmpty) {
                  return const Text(
                    'No matching investment theses.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  );
                }
                return Column(
                  children: [
                    for (final th in theses) ...[
                      NeomorphicSurface(
                        style: NeomorphicStyle.recessed,
                        padding: const EdgeInsets.all(12),
                        onTap: () => _openThesisDetail(th),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${th.symbol} · ${th.title}',
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                StatusPill(
                                  label: th.status.label,
                                  color: switch (th.status) {
                                    ThesisStatus.active => AppColors.positive,
                                    ThesisStatus.invalidated =>
                                      AppColors.negative,
                                    ThesisStatus.archived =>
                                      AppColors.textMuted,
                                    _ => AppColors.accent,
                                  },
                                  icon: switch (th.status) {
                                    ThesisStatus.active =>
                                      Icons.check_circle_outline_rounded,
                                    ThesisStatus.underReview =>
                                      Icons.schedule_rounded,
                                    ThesisStatus.invalidated =>
                                      Icons.cancel_outlined,
                                    ThesisStatus.archived =>
                                      Icons.archive_outlined,
                                    ThesisStatus.researching =>
                                      Icons.search_rounded,
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              th.summary,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${th.updates.length} update(s)'
                              '${th.nextReviewDate != null ? ' · Review: ${th.nextReviewDate}' : ''}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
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
            const SizedBox(height: 18),
            const Text(
              'RESEARCH NOTES',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              onChanged: (v) => setState(() => _noteQuery = v),
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search local notes...',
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
            asyncNotes.when(
              loading: () => const SizedBox.shrink(),
              error: (err, _) => Text(
                DataErrorDiagnostic.fromError(
                  err,
                  source: 'local_database',
                  operation: 'saved records',
                ).userMessage,
                style: const TextStyle(color: AppColors.negative, fontSize: 12),
              ),
              data: (notes) {
                if (notes.isEmpty) {
                  return const Text(
                    'No saved research notes yet. Add notes from any Company screen.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  );
                }
                return Column(
                  children: [
                    for (final n in notes) ...[
                      NeomorphicSurface(
                        style: NeomorphicStyle.recessed,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.title as String,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              n.body as String,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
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
