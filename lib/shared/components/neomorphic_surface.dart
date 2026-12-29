import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

enum NeomorphicStyle { elevated, recessed, flat }

/// Reusable grey neomorphic surface with restrained inset/outset shadows.
class NeomorphicSurface extends StatelessWidget {
  const NeomorphicSurface({
    super.key,
    required this.child,
    this.style = NeomorphicStyle.elevated,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 16,
    this.onTap,
  });

  final Widget child;
  final NeomorphicStyle style;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);

    final (
      Color color,
      List<BoxShadow> shadows,
      Border border,
    ) = switch (style) {
      NeomorphicStyle.elevated => (
        AppColors.elevatedSurface,
        const [
          BoxShadow(
            color: AppColors.shadowDark,
            offset: Offset(4, 4),
            blurRadius: 10,
            spreadRadius: 0.5,
          ),
          BoxShadow(
            color: AppColors.shadowLight,
            offset: Offset(-3, -3),
            blurRadius: 8,
          ),
        ],
        Border.all(
          color: AppColors.borderSubtle.withValues(alpha: 0.5),
          width: 0.75,
        ),
      ),
      NeomorphicStyle.recessed => (
        AppColors.secondarySurface,
        const [
          BoxShadow(
            color: AppColors.shadowLight,
            offset: Offset(1, 1),
            blurRadius: 2,
          ),
        ],
        Border.all(
          color: AppColors.shadowDark.withValues(alpha: 0.9),
          width: 1,
        ),
      ),
      NeomorphicStyle.flat => (
        AppColors.elevatedSurface,
        const <BoxShadow>[],
        Border.all(
          color: AppColors.borderSubtle.withValues(alpha: 0.6),
          width: 0.75,
        ),
      ),
    };

    final container = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: border,
        boxShadow: shadows,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: onTap != null
            ? InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );

    return container;
  }
}
