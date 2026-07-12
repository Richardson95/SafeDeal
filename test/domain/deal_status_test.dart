import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/deal_status.dart';

void main() {
  group('terminal states', () {
    test('accept no further transitions', () {
      for (final s in DealStatus.values.where((s) => s.isTerminal)) {
        expect(
          s.allowedTransitions,
          isEmpty,
          reason: '${s.name} is terminal but offers transitions',
        );
      }
    });

    test('non-terminal states always offer a way out', () {
      for (final s in DealStatus.values.where((s) => !s.isTerminal)) {
        expect(
          s.allowedTransitions,
          isNotEmpty,
          reason: '${s.name} is a dead end — a deal could get stuck there',
        );
      }
    });
  });

  group('fund custody', () {
    test('only funded, delivered and disputed hold money', () {
      final holding =
          DealStatus.values.where((s) => s.holdsFunds).toSet();
      expect(holding, {
        DealStatus.funded,
        DealStatus.delivered,
        DealStatus.disputed,
      });
    });

    test('a funded deal can never be plain-cancelled', () {
      // Money is already held; it must exit via `refunded`, a ledger event.
      expect(
        DealStatus.funded.canTransitionTo(DealStatus.cancelled),
        isFalse,
      );
      expect(DealStatus.funded.canTransitionTo(DealStatus.refunded), isTrue);
    });

    test('funds cannot be released from an unfunded deal', () {
      expect(
        DealStatus.awaitingFunding.canTransitionTo(DealStatus.completed),
        isFalse,
      );
      expect(
        DealStatus.draft.canTransitionTo(DealStatus.completed),
        isFalse,
      );
    });

    test('a disputed deal ends in a ruling, or resumes where it began', () {
      // Widened when withdrawal was added. The enum has no memory of which
      // state a dispute was opened from, so it permits both resumable ones;
      // `Deal.transitionTo` rejects the wrong one using `preDisputeStatus`.
      // See dispute_resolution_test.dart.
      expect(DealStatus.disputed.allowedTransitions, {
        DealStatus.completed,
        DealStatus.refunded,
        DealStatus.funded,
        DealStatus.delivered,
      });
    });

    test('a dispute can only resume into a state that holds funds', () {
      final resumable = DealStatus.disputed.allowedTransitions
          .where((s) => !s.isTerminal)
          .toSet();

      expect(resumable, DealStatus.disputableFrom);
      expect(
        resumable.every((s) => s.holdsFunds),
        isTrue,
        reason: 'resuming into a state without frozen money would lose it',
      );
    });

    test('a dispute never resumes into an unfunded or closed state', () {
      for (final s in [
        DealStatus.draft,
        DealStatus.pendingAcceptance,
        DealStatus.awaitingFunding,
        DealStatus.cancelled,
        DealStatus.expired,
        DealStatus.declined,
      ]) {
        expect(
          DealStatus.disputed.canTransitionTo(s),
          isFalse,
          reason: 'disputed -> ${s.name} would strand the frozen funds',
        );
      }
    });
  });

  group('happy path', () {
    test('walks draft -> completed through every legal step', () {
      const path = [
        DealStatus.draft,
        DealStatus.pendingAcceptance,
        DealStatus.awaitingFunding,
        DealStatus.funded,
        DealStatus.delivered,
        DealStatus.completed,
      ];

      for (var i = 0; i < path.length - 1; i++) {
        expect(
          path[i].canTransitionTo(path[i + 1]),
          isTrue,
          reason: '${path[i].name} -> ${path[i + 1].name} should be legal',
        );
      }
    });

    test('step indices are monotonic and match the label count', () {
      expect(DealStatus.happyPathLabels.length, 5);
      expect(DealStatus.draft.happyPathStep, 0);
      expect(DealStatus.funded.happyPathStep, 2);
      expect(DealStatus.completed.happyPathStep, 4);
    });

    test('off-track states have no step', () {
      expect(DealStatus.disputed.happyPathStep, isNull);
      expect(DealStatus.refunded.happyPathStep, isNull);
      expect(DealStatus.expired.happyPathStep, isNull);
    });
  });

  test('every status has a non-empty label and explainer', () {
    for (final s in DealStatus.values) {
      expect(s.label, isNotEmpty);
      expect(s.explainer, isNotEmpty);
    }
  });
}
