import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/portfolio_research_repository.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';

final portfolioResearchRepositoryProvider =
    Provider<PortfolioResearchRepository>(
      (ref) => PortfolioResearchRepository(ref.watch(appDatabaseProvider)),
    );

final researchPortfoliosProvider = FutureProvider<List<PortfolioSummaryView>>(
  (ref) => ref.watch(portfolioResearchRepositoryProvider).loadPortfolios(),
);

class PortfolioResearchScreen extends ConsumerWidget {
  const PortfolioResearchScreen({super.key});

  Future<void> _addTransaction(
    BuildContext context,
    WidgetRef ref,
    PortfolioSummaryView pf,
  ) async {
    final db = ref.read(appDatabaseProvider);
    final equities = await db.select(db.instruments).get();
    final eqList = equities.where((i) => i.instrumentType == 'EQUITY').toList()
      ..sort((a, b) => a.symbol.compareTo(b.symbol));
    if (!context.mounted) return;
    if (eqList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No stored equities available. Sync market data first.',
          ),
        ),
      );
      return;
    }

    int selectedInstId = eqList.first.id;
    String txType = 'BUY';
    final dateCtrl = TextEditingController(
      text: DateTime.now().toUtc().toIso8601String().split('T').first,
    );
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final feesCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: Text(
            'Add Transaction · ${pf.name}',
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedInstId,
                  dropdownColor: AppColors.elevatedSurface,
                  decoration: const InputDecoration(labelText: 'Equity'),
                  items: [
                    for (final e in eqList)
                      DropdownMenuItem(value: e.id, child: Text(e.symbol)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => selectedInstId = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: txType,
                  dropdownColor: AppColors.elevatedSurface,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'BUY', child: Text('BUY')),
                    DropdownMenuItem(value: 'SELL', child: Text('SELL')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => txType = v);
                  },
                ),
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Date (YYYY-MM-DD)',
                  ),
                ),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Quantity'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Price (INR)'),
                ),
                TextField(
                  controller: feesCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Fees (INR)'),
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
                'Save',
                style: TextStyle(color: AppColors.accent),
              ),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
      final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
      final fees = double.tryParse(feesCtrl.text.trim()) ?? 0;
      try {
        await ref
            .read(portfolioResearchRepositoryProvider)
            .recordTransaction(
              portfolioId: pf.id,
              instrumentId: selectedInstId,
              transactionType: txType,
              tradeDate: dateCtrl.text.trim(),
              quantity: qty,
              price: price,
              fees: fees,
            );
        ref.invalidate(researchPortfoliosProvider);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Transaction rejected: $e')));
        }
      }
    }
  }

  Future<void> _createPortfolio(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.elevatedSurface,
        title: const Text(
          'New Research Portfolio',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Portfolio name'),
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
      await ref
          .read(portfolioResearchRepositoryProvider)
          .createPortfolio(name: ctrl.text);
      ref.invalidate(researchPortfoliosProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPortfolios = ref.watch(researchPortfoliosProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Research Portfolios'),
        actions: [
          IconButton(
            tooltip: 'New Portfolio',
            icon: const Icon(Icons.add_rounded, color: AppColors.accent),
            onPressed: () => _createPortfolio(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncPortfolios.when(
          loading: () => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: const [
              SkeletonCard(height: 110),
              SizedBox(height: 12),
              SkeletonCard(height: 110),
            ],
          ),
          error: (e, _) => StateMessageCard(
            icon: Icons.error_outline_rounded,
            title: 'Portfolio Error',
            message: DataErrorDiagnostic.fromError(
              e,
              source: 'local_database',
              operation: 'research portfolios',
            ).userMessage,
            accentColor: AppColors.negative,
          ),
          data: (portfolios) {
            if (portfolios.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: StateMessageCard(
                  icon: Icons.pie_chart_outline_rounded,
                  title: 'No Research Portfolios',
                  message:
                      'Create a manual local portfolio to track invested value, EOD market value, and sector concentration. No broker integration is used.',
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                for (final pf in portfolios) ...[
                  NeomorphicSurface(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                pf.name,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Add Transaction',
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 19,
                                color: AppColors.accent,
                              ),
                              onPressed: () =>
                                  _addTransaction(context, ref, pf),
                            ),
                            IconButton(
                              tooltip: 'Delete Portfolio',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(portfolioResearchRepositoryProvider)
                                    .deletePortfolio(pf.id);
                                ref.invalidate(researchPortfoliosProvider);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        MetricRow(
                          label: 'Invested Value',
                          value:
                              FinanceFormat.number(pf.totalInvestedValue) ??
                              '—',
                        ),
                        MetricRow(
                          label: 'EOD Market Value',
                          value:
                              FinanceFormat.number(pf.totalMarketValue) ??
                              'Incomplete',
                        ),
                        MetricRow(
                          label: 'Unrealized P&L',
                          value:
                              FinanceFormat.number(pf.totalUnrealizedPnl) ??
                              'Incomplete',
                          valueColor: FinanceFormat.signColor(
                            pf.totalUnrealizedPnl,
                          ),
                        ),
                        MetricRow(
                          label: 'Realized P&L',
                          value: FinanceFormat.number(pf.realizedPnl) ?? '0.00',
                          valueColor: FinanceFormat.signColor(pf.realizedPnl),
                        ),
                        MetricRow(
                          label: 'Total Fees (BUY + SELL)',
                          value: FinanceFormat.number(pf.totalFees) ?? '0.00',
                          valueColor: AppColors.textMuted,
                        ),
                        if (pf.totalReturn != null)
                          MetricRow(
                            label: 'Total Return',
                            value: FinanceFormat.number(pf.totalReturn) ?? '—',
                            valueColor: FinanceFormat.signColor(pf.totalReturn),
                            icon: pf.totalReturn! >= 0
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                          ),
                        if (pf.totalUnrealizedReturnPct != null) ...[
                          const SizedBox(height: 4),
                          MetricValueText(
                            value: pf.totalUnrealizedReturnPct,
                            fontSize: 12,
                          ),
                        ],
                        for (final w in pf.warnings) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Warning: $w',
                            style: const TextStyle(
                              color: AppColors.negative,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        if (pf.positions.isNotEmpty) ...[
                          const Divider(height: 18),
                          for (final pos in pf.positions)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${pos.symbol} (${pos.quantity.toStringAsFixed(0)} @ ${pos.avgPurchasePrice.toStringAsFixed(2)})',
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    pos.weightPct != null
                                        ? '${pos.weightPct!.toStringAsFixed(1)}%'
                                        : '—',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
