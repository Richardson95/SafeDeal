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
    test('bank transfer is free; card is not', () {
      expect(PaymentChannel.bankTransfer.hasProcessingFee, isFalse);
      expect(PaymentChannel.card.hasProcessingFee, isTrue);
    });

    Money card(num major) =>
        PaymentChannel.card.processingFeeOn(Money.fromMajor(major));

    test('bank transfer adds nothing', () {
      expect(
        PaymentChannel.bankTransfer.processingFeeOn(Money.fromMajor(50000)),
        Money.fromMajor(0),
      );
    });

    test('card adds 1.5% + ₦100, grossed up so escrow gets the full amount',
        () {
      expect(card(5000), Money.fromMajor(177.66));
      expect(card(50000), Money.fromMajor(862.94));
      expect(card(100000), Money.fromMajor(1624.37));
    });

    test('card charge never exceeds Paystack\'s ₦2,000 cap', () {
      expect(card(126000), Money.fromMajor(2000));
      expect(card(1000000), Money.fromMajor(2000));
      expect(card(50000000), Money.fromMajor(2000));
    });

    test('after Paystack\'s cut, exactly the deal amount is left', () {
      for (var major = 5000; major <= 300000; major += 777) {
        final net = Money.fromMajor(major);
        final charged = net + PaymentChannel.card.processingFeeOn(net);
        final kept = charged - PaystackCardPricing.feeOn(charged);
        expect(kept >= net, isTrue, reason: 'short at ₦$major');
        // And not overcharged: one kobo less would leave escrow short.
        final less = charged - const Money(1);
        expect(less - PaystackCardPricing.feeOn(less) < net, isTrue,
            reason: 'overcharged at ₦$major');
      }
    });

    test('the ₦100 is waived on payments under ₦2,500', () {
      expect(PaystackCardPricing.feeOn(Money.fromMajor(2000)),
          Money.fromMajor(30));
      expect(PaystackCardPricing.feeOn(Money.fromMajor(2500)),
          Money.fromMajor(137.5));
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
