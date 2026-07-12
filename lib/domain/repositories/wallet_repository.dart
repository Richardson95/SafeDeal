import '../models/money.dart';
import '../models/payment_method.dart';
import '../models/wallet_transaction.dart';

sealed class WalletFailure implements Exception {
  const WalletFailure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class NotEnoughFunds extends WalletFailure {
  const NotEnoughFunds(this.available)
      : super('You do not have enough available balance.');

  /// Spendable balance, which excludes anything held in escrow.
  final Money available;
}

class AmountTooSmall extends WalletFailure {
  const AmountTooSmall(this.minimum) : super('That amount is below the minimum.');
  final Money minimum;
}

class NoBankAccount extends WalletFailure {
  const NoBankAccount()
      : super('Add a bank account before withdrawing.');
}

class WalletNetworkFailure extends WalletFailure {
  const WalletNetworkFailure()
      : super('We could not reach SafeDeal. Your money is safe — try again.');
}

/// The user's money, outside of any single deal.
///
/// Two balances, always distinguished:
///   * [availableBalance] — spendable right now.
///   * escrow balance — held against live deals, and *not* spendable.
///
/// A wallet that reports one number for both is lying to somebody.
abstract interface class WalletRepository {
  Stream<Money> availableBalance();

  /// Newest first.
  Stream<List<WalletTransaction>> watchTransactions();

  Stream<List<BankAccount>> watchBankAccounts();

  /// Minimum top-up. Below this, processor fees exceed the deposit.
  static final minimumDeposit = Money.fromMajor(500);

  static final minimumWithdrawal = Money.fromMajor(1000);

  /// Throws [AmountTooSmall], [WalletNetworkFailure].
  Future<WalletTransaction> deposit(Money amount, PaymentChannel channel);

  /// Throws [NotEnoughFunds], [AmountTooSmall], [NoBankAccount].
  Future<WalletTransaction> withdraw(Money amount, String bankAccountId);
}
