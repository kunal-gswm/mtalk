import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Centralized motion tokens and reduced-motion helpers for MoneyTalks.
abstract final class AppMotion {
  // Duration tokens
  static const Duration micro = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration contentReveal = Duration(milliseconds: 300);
  static const Duration complex = Duration(milliseconds: 420);
  static const Duration splashTotal = Duration(milliseconds: 760);

  // Easing curves
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve standardCurve = Curves.easeInOutCubic;
  static const Curve exitCurve = Curves.easeOut;

  /// Respects Android/system reduced-motion accessibility settings.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration effectiveDuration(BuildContext context, Duration base) {
    return reduceMotion(context) ? Duration.zero : base;
  }

  /// Subtle fade + small vertical translation route transition for secondary screens.
  static CustomTransitionPage<T> fadeSlidePage<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      transitionDuration: standard,
      reverseTransitionDuration: micro,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reduceMotion(context)) return child;
        final curved = CurvedAnimation(parent: animation, curve: enterCurve);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
