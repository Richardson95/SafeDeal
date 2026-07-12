import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/design_system/design_system.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';

/// Pumps [child] under a real SafeDeal theme, in the requested brightness.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.dark ? SdTheme.dark() : SdTheme.light(),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  group('theme', () {
    testWidgets('exposes SdColors in both brightnesses', (tester) async {
      late SdColors light;
      await _pump(
        tester,
        Builder(builder: (context) {
          light = context.colors;
          return const SizedBox();
        }),
      );
      expect(light.isDark, isFalse);

      late SdColors dark;
      await _pump(
        tester,
        Builder(builder: (context) {
          dark = context.colors;
          return const SizedBox();
        }),
        brightness: Brightness.dark,
      );
      // MaterialApp cross-fades themes via AnimatedTheme, and SdColors.lerp
      // deliberately flips `brightness` at the midpoint. Pumping a single
      // frame would sample the transition, not the destination.
      await tester.pumpAndSettle();
      expect(dark.isDark, isTrue);

      // The canvas must actually invert, not merely claim to.
      expect(dark.background, isNot(light.background));
      expect(dark.textPrimary, isNot(light.textPrimary));
    });

    testWidgets('context.colors falls back outside an SdTheme', (tester) async {
      late SdColors resolved;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(builder: (context) {
            resolved = context.colors;
            return const SizedBox();
          }),
        ),
      );
      expect(resolved, isNotNull);
    });
  });

  group('SdButton', () {
    testWidgets('fires onPressed when enabled', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        SdButton(label: 'Release', onPressed: () => taps++),
      );
      await tester.tap(find.text('Release'));
      expect(taps, 1);
    });

    testWidgets('a null callback disables it', (tester) async {
      await _pump(tester, const SdButton(label: 'Release', onPressed: null));
      await tester.tap(find.text('Release'));
      // No exception, no callback — nothing to assert but the absence of both.
      expect(find.text('Release'), findsOneWidget);
    });

    testWidgets('loading suppresses taps and hides the label', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        SdButton(label: 'Release', isLoading: true, onPressed: () => taps++),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byType(SdButton));
      expect(
        taps,
        0,
        reason: 'a double-tapped release button would move funds twice',
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('SdStatusPill', () {
    testWidgets('renders the status label in caps', (tester) async {
      await _pump(tester, const SdStatusPill(DealStatus.funded));
      expect(find.text('IN ESCROW'), findsOneWidget);
    });

    testWidgets('funded is navy, completed is green — never confused',
        (tester) async {
      late SdColors c;
      await _pump(
        tester,
        Builder(builder: (context) {
          c = context.colors;
          return const SizedBox();
        }),
      );

      // Money held is not money paid. These must not share a colour.
      expect(DealStatus.funded.tone(c), c.escrowHeld);
      expect(DealStatus.completed.tone(c), c.success);
      expect(DealStatus.funded.tone(c), isNot(DealStatus.completed.tone(c)));
    });
  });

  group('SdAmount', () {
    testWidgets('formats naira and hides digits when obscured',
        (tester) async {
      await _pump(tester, SdAmount(Money.fromMajor(985000)));
      expect(find.text('₦985,000'), findsOneWidget);

      await _pump(tester, SdAmount(Money.fromMajor(985000), obscured: true));
      expect(find.text('₦985,000'), findsNothing);
      expect(find.textContaining('•'), findsOneWidget);
    });
  });

  group('SdTrustRing', () {
    testWidgets('animates to the score and labels it', (tester) async {
      final score = TrustScore.compute(
        completedDeals: 25,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 365,
        verification: VerificationLevel.business,
      );
      await _pump(tester, SdTrustRing(score: score));

      // Mid-flight the counter is below the target.
      await tester.pump(const Duration(milliseconds: 50));
      // Settle the tween.
      await tester.pumpAndSettle();
      expect(find.text('${score.value}'), findsOneWidget);
      expect(find.text('TRUST'), findsOneWidget);
    });
  });

  group('SdEscrowStepper', () {
    testWidgets('shows the five happy-path labels when on track',
        (tester) async {
      await _pump(
        tester,
        const SizedBox(
          width: 380,
          child: SdEscrowStepper(status: DealStatus.funded),
        ),
      );
      for (final label in DealStatus.happyPathLabels) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('a disputed deal shows no progress bar, only an explainer',
        (tester) async {
      await _pump(
        tester,
        const SizedBox(
          width: 380,
          child: SdEscrowStepper(status: DealStatus.disputed),
        ),
      );
      // Claiming a disputed deal is "70% done" would be a lie told with a UI.
      expect(find.text('Fund escrow'), findsNothing);
      expect(find.textContaining('frozen'), findsOneWidget);
    });
  });

  group('SdLogoMark', () {
    testWidgets('paints without an asset', (tester) async {
      await _pump(tester, const SdLogoMark(size: 64));
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}
