import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';

/// Subtle press-scale micro-interaction respecting reduced-motion settings.
class PressScaleFeedback extends StatefulWidget {
  const PressScaleFeedback({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.985,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  @override
  State<PressScaleFeedback> createState() => _PressScaleFeedbackState();
}

class _PressScaleFeedbackState extends State<PressScaleFeedback> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = (_pressed && !AppMotion.reduceMotion(context))
        ? widget.pressedScale
        : 1.0;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null
          ? null
          : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: scale,
        duration: AppMotion.effectiveDuration(context, AppMotion.micro),
        curve: AppMotion.enterCurve,
        child: widget.child,
      ),
    );
  }
}

/// Smoothly transitions between two *actual* formatted financial values
/// without fabricating intermediate market numbers.
class AnimatedMetricText extends StatelessWidget {
  const AnimatedMetricText({
    super.key,
    required this.text,
    required this.style,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.effectiveDuration(context, AppMotion.standard);
    if (duration == Duration.zero) {
      return Text(text, style: style, textAlign: textAlign);
    }

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.enterCurve,
      switchOutCurve: AppMotion.exitCurve,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: Text(
        text,
        key: ValueKey(text),
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}
