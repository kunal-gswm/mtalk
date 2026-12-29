import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'neomorphic_surface.dart';

/// Clean placeholder screen used in Phase 0 for each navigation destination.
class NeomorphicSectionPlaceholder extends StatelessWidget {
  const NeomorphicSectionPlaceholder({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.question,
    required this.plannedItems,
    this.actions,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String question;
  final List<String> plannedItems;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: actions,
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
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NeomorphicSurface(
                    style: NeomorphicStyle.recessed,
                    padding: const EdgeInsets.all(12),
                    borderRadius: 12,
                    child: Icon(icon, color: AppColors.accent, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(subtitle, style: textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(question, style: textTheme.bodyMedium),
                      ],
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
                    'PHASE 0 FOUNDATION',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.accent,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No market data has been synced yet. This screen is a '
                    'placeholder ready for the upcoming ingestion and '
                    'analytics phases.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  ...plannedItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: SizedBox(
                              width: 5,
                              height: 5,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: AppColors.textMuted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(item, style: textTheme.bodySmall),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
