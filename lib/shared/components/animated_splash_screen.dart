import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// Branded launch splash matching Android's native `#292A2E` launch background.
///
/// Sequence:
/// 1. Dark `#292A2E` background (continuous from native launch screen).
/// 2. Sequential reveal of the three ascending structural bars logo.
/// 3. Subtle fade + upward reveal of the MoneyTalks wordmark.
/// 4. Smooth fade-out into the live application (zero artificial hold).
class MoneyTalksAnimatedSplash extends StatefulWidget {
  const MoneyTalksAnimatedSplash({
    super.key,
    required this.onFinished,
    this.initializationError,
    this.onRetry,
  });

  final VoidCallback onFinished;
  final String? initializationError;
  final VoidCallback? onRetry;

  @override
  State<MoneyTalksAnimatedSplash> createState() =>
      _MoneyTalksAnimatedSplashState();
}

class _MoneyTalksAnimatedSplashState extends State<MoneyTalksAnimatedSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _bar1;
  late final Animation<double> _bar2;
  late final Animation<double> _bar3;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<Offset> _wordmarkSlide;
  late final Animation<double> _overlayOpacity;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.splashTotal,
    );

    _bar1 = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.30, curve: AppMotion.enterCurve),
    );
    _bar2 = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.12, 0.42, curve: AppMotion.enterCurve),
    );
    _bar3 = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.24, 0.54, curve: AppMotion.enterCurve),
    );
    _wordmarkOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 0.70, curve: AppMotion.enterCurve),
    );
    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(_wordmarkOpacity);
    _overlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.76, 1.0, curve: AppMotion.exitCurve),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          widget.initializationError == null &&
          mounted) {
        widget.onFinished();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.initializationError != null) return;
    if (AppMotion.reduceMotion(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished();
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initializationError != null) {
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.negative,
                  size: 36,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unable to Initialize MoneyTalks',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.initializationError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (widget.onRetry != null) ...[
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: widget.onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return IgnorePointer(
          ignoring: _overlayOpacity.value < 0.1,
          child: Opacity(
            opacity: _overlayOpacity.value,
            child: ColoredBox(
              color: AppColors.background,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Three ascending stepped structural bars emblem
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.elevatedSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.borderSubtle.withValues(
                              alpha: 0.7,
                            ),
                            width: 1,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _AnimatedBar(
                                animation: _bar1,
                                height: 22,
                                color: AppColors.textSecondary,
                              ),
                              _AnimatedBar(
                                animation: _bar2,
                                height: 36,
                                color: AppColors.accent,
                              ),
                              _AnimatedBar(
                                animation: _bar3,
                                height: 50,
                                color: AppColors.positive,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FadeTransition(
                      opacity: _wordmarkOpacity,
                      child: SlideTransition(
                        position: _wordmarkSlide,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Money',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'Talks',
                                    style: TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'INDIAN EQUITY RESEARCH',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 2.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AnimatedBar extends StatelessWidget {
  const _AnimatedBar({
    required this.animation,
    required this.height,
    required this.color,
  });

  final Animation<double> animation;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: animation.value,
      child: Transform.scale(
        scaleY: 0.25 + (0.75 * animation.value),
        alignment: Alignment.bottomCenter,
        child: Container(
          width: 12,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
