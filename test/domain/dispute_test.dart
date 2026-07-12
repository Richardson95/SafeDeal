import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/app_notification.dart';
import 'package:safedeal/domain/models/dispute.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/payment_method.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';

Dispute _dispute({
  DisputeStatus status = DisputeStatus.awaitingEvidence,
  DateTime? openedAt,
}) =>
    Dispute(
      id: 'd1',
      dealId: 'deal_1',
      reason: DisputeReason.notAsDescribed,
      description: 'Wrong item',
      openedByName: 'Adaeze',
      openedByIsBuyer: true,
      openedAt: openedAt ?? DateTime.now(),
      status: status,
    );

void main() {
  group('dispute status', () {
    test('only awaitingEvidence accepts new evidence', () {
      for (final s in DisputeStatus.values) {
        expect(
          s.acceptsEvidence,
          s == DisputeStatus.awaitingEvidence,
          reason: '${s.name} evidence window',
        );
      }
    });

    test('resolved statuses are exactly the three terminal ones', () {
      final resolved =
          DisputeStatus.values.where((s) => s.isResolved).toSet();
      expect(resolved, {
        DisputeStatus.resolvedForBuyer,
        DisputeStatus.resolvedForSeller,
        DisputeStatus.withdrawn,
      });
    });
  });

  group('evidence window', () {
    test('closes five days after opening', () {
      final opened = DateTime(2026, 7, 1);
      final d = _dispute(openedAt: opened);
      expect(d.evidenceClosesAt, opened.add(const Duration(days: 5)));
    });

    test('never reports negative time remaining', () {
      final d = _dispute(openedAt: DateTime(2020));
      expect(d.timeLeftForEvidence, Duration.zero);
    });

    test('a fresh dispute has nearly the full window left', () {
      final d = _dispute();
      expect(d.timeLeftForEvidence.inDays, greaterThanOrEqualTo(4));
    });
  });

  group('trust score recompute', () {
    test('withVerification preserves history and moves the score', () {
      final before = TrustScore.compute(
        completedDeals: 10,
        disputesLost: 1,
        disputesWon: 0,
        accountAgeDays: 200,
        verification: VerificationLevel.basic,
      );
      final after = before.withVerification(VerificationLevel.business);

      expect(after.completedDeals, before.completedDeals);
      expect(after.disputesLost, before.disputesLost);
      expect(after.accountAgeDays, before.accountAgeDays);
      expect(after.verification, VerificationLevel.business);
      expect(
        after.value,
        greaterThan(before.value),
        reason: 'verifying must visibly raise the score',
      );
    });

    test('atAge only changes the longevity component', () {
      final young = TrustScore.compute(
        completedDeals: 5,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 10,
        verification: VerificationLevel.identity,
      );
      final old = young.atAge(365);

      expect(old.completedDeals, young.completedDeals);
      expect(old.value, greaterThan(young.value));
    });
  });

  group('payment channels', () {
    test('only the wallet draws from the internal balance', () {
      for (final ch in PaymentChannel.values) {
        expect(ch.drawsFromWallet, ch == PaymentChannel.wallet);
      }
    });

    test('wallet and bank transfer are free; card and USSD are not', () {
      expect(PaymentChannel.wallet.hasProcessingFee, isFalse);
      expect(PaymentChannel.bankTransfer.hasProcessingFee, isFalse);
      expect(PaymentChannel.card.hasProcessingFee, isTrue);
      expect(PaymentChannel.ussd.hasProcessingFee, isTrue);
    });

    test('processing fee uses basis points, not floats', () {
      // 1.5% of ₦100,000 is exactly ₦1,500.
      expect(
        PaymentChannel.card.processingFeeOn(Money.fromMajor(100000)),
        Money.fromMajor(1500),
      );
    });
  });

  group('notification policy', () {
    test('security, money and dispute alerts cannot be muted', () {
      expect(NotificationKind.security.isMandatory, isTrue);
      expect(NotificationKind.money.isMandatory, isTrue);
      expect(NotificationKind.dispute.isMandatory, isTrue);
    });

    test('deal updates and announcements are optional', () {
      expect(NotificationKind.deal.isMandatory, isFalse);
      expect(NotificationKind.announcement.isMandatory, isFalse);
    });
  });

  group('bank account', () {
    test('never exposes more than the last four digits', () {
      const account = BankAccount(
        id: 'b1',
        bankName: 'GTBank',
        accountName: 'Adaeze Okonkwo',
        last4: '4521',
      );
      expect(account.masked, '•••• 4521');
      expect(account.masked, isNot(contains('0123')));
    });
  });
}
