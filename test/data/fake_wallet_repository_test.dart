import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_wallet_repository.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/payment_method.dart';
import 'package:safedeal/domain/models/wallet_transaction.dart';
import 'package:safedeal/domain/repositories/wallet_repository.dart';

void main() {
  late FakeWalletRepository repo;

  setUp(() => repo = FakeWalletRepository(latency: Duration.zero));
  tearDown(() => repo.dispose());

  group('balance derivation', () {
    test('is the sum of settled credits minus settled debits', () async {
      final balance = await repo.availableBalance().first;
      final txns = await repo.watchTransactions().first;

      final expected = txns
          .where((t) => t.status == TransactionStatus.completed)
          .fold(
            Money.zero,
            (sum, t) => t.type.isCredit ? sum + t.amount : sum - t.amount,
          );

      expect(balance, expected);
      expect(balance, Money.fromMajor(184500));
    });

    test('excludes pending transactions', () async {
      final before = await repo.availableBalance().first;

      // A bank transfer settles later, so it must not be spendable now.
      await repo.deposit(Money.fromMajor(10000), PaymentChannel.bankTransfer);

      final after = await repo.availableBalance().first;
      expect(
        after,
        before,
        reason: 'a pending deposit is not yet spendable money',
      );
    });

    test('a card deposit settles immediately and raises the balance',
        () async {
      final before = await repo.availableBalance().first;
      final txn = await repo.deposit(Money.fromMajor(5000), PaymentChannel.card);

      expect(txn.status, TransactionStatus.completed);
      expect(await repo.availableBalance().first, before + Money.fromMajor(5000));
    });
  });

  group('deposit', () {
    test('rejects an amount below the minimum', () {
      expect(
        () => repo.deposit(Money.fromMajor(100), PaymentChannel.card),
        throwsA(isA<AmountTooSmall>()),
      );
    });
  });

  group('withdraw', () {
    test('rejects more than the available balance', () {
      expect(
        () => repo.withdraw(Money.fromMajor(999999), 'bank_1'),
        throwsA(isA<NotEnoughFunds>()),
      );
    });

    test('enforces the withdrawal minimum before the balance check', () {
      expect(
        () => repo.withdraw(Money.fromMajor(10), 'bank_1'),
        throwsA(isA<AmountTooSmall>()),
      );
    });

    test('a successful withdrawal is pending, not settled', () async {
      final txn = await repo.withdraw(Money.fromMajor(50000), 'bank_1');
      expect(txn.status, TransactionStatus.pending);
      expect(txn.type, TransactionType.withdrawal);
    });

    test('a pending withdrawal does not yet reduce the balance', () async {
      final before = await repo.availableBalance().first;
      await repo.withdraw(Money.fromMajor(50000), 'bank_1');
      expect(await repo.availableBalance().first, before);
    });
  });

  group('signed display', () {
    test('credits and debits carry the right sign', () {
      final credit = WalletTransaction(
        id: '1',
        type: TransactionType.deposit,
        amount: Money.fromMajor(1000),
        status: TransactionStatus.completed,
        createdAt: DateTime(2026),
      );
      final debit = WalletTransaction(
        id: '2',
        type: TransactionType.withdrawal,
        amount: Money.fromMajor(1000),
        status: TransactionStatus.completed,
        createdAt: DateTime(2026),
      );

      expect(credit.signedAmount, startsWith('+'));
      // U+2212 minus, not a hyphen.
      expect(debit.signedAmount, startsWith('−'));
    });

    test('escrow hold is a debit, escrow release is a credit', () {
      expect(TransactionType.escrowHold.isCredit, isFalse);
      expect(TransactionType.escrowRelease.isCredit, isTrue);
      expect(TransactionType.fee.isCredit, isFalse);
      expect(TransactionType.refund.isCredit, isTrue);
    });
  });
}
