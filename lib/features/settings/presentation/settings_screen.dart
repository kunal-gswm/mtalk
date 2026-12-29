import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/adapters/models/adapter_models.dart';
import '../../../shared/components/neomorphic_surface.dart';
import 'settings_controller.dart';

/// Minimal Phase 1 data-management & manual sync screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settingsSyncControllerProvider);
    final controller = ref.read(settingsSyncControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    final statusColor = switch (state.status) {
      SyncStatus.success => AppColors.positive,
      SyncStatus.partialSuccess => AppColors.accent,
      SyncStatus.failed => AppColors.negative,
      SyncStatus.running => AppColors.accent,
      SyncStatus.pending || SyncStatus.skipped => AppColors.textSecondary,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Data & Sync'),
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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            NeomorphicSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DATA SOURCE',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.accent,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<SyncSourceOption>(
                    initialValue: state.selectedSource,
                    dropdownColor: AppColors.elevatedSurface,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.secondarySurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColors.borderSubtle,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColors.borderSubtle,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    items: SyncSourceOption.values
                        .map(
                          (option) => DropdownMenuItem(
                            value: option,
                            child: Text(
                              option.label,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: state.isSyncing
                        ? null
                        : (value) {
                            if (value != null) controller.selectSource(value);
                          },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: state.isSyncing
                          ? null
                          : () => controller.runManualSync(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: const Color(0xFF1B1B22),
                        disabledBackgroundColor: AppColors.secondarySurface,
                        disabledForegroundColor: AppColors.textMuted,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: state.isSyncing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accent,
                              ),
                            )
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(
                        state.isSyncing ? 'Syncing...' : 'Sync Now',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: state.isSyncing
                          ? null
                          : () => controller.runSyncAll(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        side: BorderSide(
                          color: AppColors.accent.withValues(alpha: 0.6),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.sync_alt_rounded, size: 18),
                      label: const Text(
                        'Sync All 9 Sources',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            NeomorphicSurface(
              style: NeomorphicStyle.recessed,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SYNC STATUS',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textSecondary,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _StatusRow(
                    label: 'Status',
                    value: state.status.dbValue,
                    valueColor: statusColor,
                  ),
                  const SizedBox(height: 10),
                  _StatusRow(
                    label: 'Last Successful Sync',
                    value: state.lastSuccessfulSyncAt != null
                        ? state.lastSuccessfulSyncAt!
                              .toLocal()
                              .toIso8601String()
                              .replaceFirst('T', ' ')
                              .split('.')
                              .first
                        : 'Never',
                  ),
                  const SizedBox(height: 10),
                  _StatusRow(
                    label: 'Records Imported',
                    value: state.recordsImported.toString(),
                  ),
                  const SizedBox(height: 10),
                  _StatusRow(
                    label: 'Records Rejected',
                    value: state.recordsRejected.toString(),
                    valueColor: state.recordsRejected > 0
                        ? AppColors.negative
                        : AppColors.textPrimary,
                  ),
                  if (state.lastMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      state.lastMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (state.lastError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.negative.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.negative.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        state.lastError!,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.negative,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor ?? AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
