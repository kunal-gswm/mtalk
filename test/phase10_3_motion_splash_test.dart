import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/theme/app_motion.dart';
import 'package:money_talks/shared/components/animated_splash_screen.dart';
import 'package:money_talks/shared/components/motion_primitives.dart';

void main() {
  group('Phase 10.3 — Animated Splash Screen', () {
    testWidgets('Completes sequence and calls onFinished', (tester) async {
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MoneyTalksAnimatedSplash(onFinished: () => finished = true),
          ),
        ),
      );
      expect(find.text('INDIAN EQUITY RESEARCH'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(finished, isTrue);
    });

    testWidgets('Reduced motion skips splash animation immediately', (
      tester,
    ) async {
      var finished = false;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: MoneyTalksAnimatedSplash(onFinished: () => finished = true),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(finished, isTrue);
    });

    testWidgets('Displays initialization error honestly with retry', (
      tester,
    ) async {
      var retried = false;
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MoneyTalksAnimatedSplash(
              initializationError: 'Local database could not be opened.',
              onFinished: () => finished = true,
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      expect(find.text('Unable to Initialize MoneyTalks'), findsOneWidget);
      expect(find.text('Local database could not be opened.'), findsOneWidget);
      expect(finished, isFalse);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });
  });

  group('Phase 10.3 — Motion Primitives', () {
    testWidgets('AppMotion returns Duration.zero under reduced motion', (
      tester,
    ) async {
      late Duration resolved;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (ctx) {
              resolved = AppMotion.effectiveDuration(ctx, AppMotion.standard);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(resolved, Duration.zero);
    });

    testWidgets('PressScaleFeedback and AnimatedMetricText render cleanly', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PressScaleFeedback(
              onTap: () => tapped = true,
              child: const AnimatedMetricText(
                text: '+1.25%',
                style: TextStyle(fontSize: 14),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('+1.25%'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });
  });
}
