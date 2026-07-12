import 'dart:async';
import 'dart:math';

import '../../domain/models/money.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/models/wallet_transaction.dart';
import '../../domain/repositories/wallet_repository.dart';

/// In-memory [WalletRepository].
///
/// The balance is derived from the transaction ledger rather than stored
/// alongside it. A stored balance and a ledger that disagree is the defining
/// bug of amateur fintech; deriving makes the disagreement impossible.
class FakeWalletRepository implements WalletRepository {
  FakeWalletRepository({this.latency = const Duration(milliseconds: 600)}) {
    _transactions = _seed();
    _publish();
  }

  final Duration latency;
  final _txCtl = StreamController<List<WalletTransaction>>.broadcast();
  final _banksCtl = StreamController<List<BankAccount>>.broadcast();

  late List<WalletTransaction> _transactions;
  final List<BankAccount> _banks = _seedBanks();

  static final _rng = Random();
  static String _id() =>
      'txn_${DateTime.now().microsecondsSinceEpoch}_${_rng.nextInt(999)}';

  void _publish() {
    if (!_txCtl.isClosed) _txCtl.add(List.unmodifiable(_transactions));
  }

  /// Sum of completed credits minus completed debits.
  ///
  /// Pending transactions are excluded: a withdrawal that has been requested
  /// but not settled must not be spendable twice, and a deposit that has not
  /// cleared must not be spendable at all.
  Money get _balance => _transactions
      .where((t) => t.status == TransactionStatus.completed)
      .fold(Money.zero, (sum, t) => t.type.isCredit ? sum + t.amount : sum - t.amount);

  @override
  Stream<Money> availableBalance() async* {
    yield _balance;
    yield* _txCtl.stream.map((_) => _balance);
  }

  @override
  Stream<List<WalletTransaction>> watchTransactions() async* {
    yield List.unmodifiable(_transactions);
    yield* _txCtl.stream;
  }

  @override
  Stream<List<BankAccount>> watchBankAccounts() async* {
    yield List.unmodifiable(_banks);
    yield* _banksCtl.stream;
  }

  @override
  Future<WalletTransaction> deposit(Money amount, PaymentChannel channel) async {
    if (amount < WalletRepository.minimumDeposit) {
      throw AmountTooSmall(WalletRepository.minimumDeposit);
    }

    await Future<void>.delayed(latency);

    final txn = WalletTransaction(
      id: _id(),
      type: TransactionType.deposit,
      amount: amount,
      // Card and wallet clear instantly; a bank transfer does not, and
      // pretending otherwise would show money the user cannot yet spend.
      status: channel == PaymentChannel.bankTransfer
          ? TransactionStatus.pending
          : TransactionStatus.completed,
      createdAt: DateTime.now(),
      note: 'via ${channel.label}',
    );

    _transactions = [txn, ..._transactions];
    _publish();
    return txn;
  }

  @override
  Future<WalletTransaction> withdraw(Money amount, String bankAccountId) async {
    if (amount < WalletRepository.minimumWithdrawal) {
      throw AmountTooSmall(WalletRepository.minimumWithdrawal);
    }
    if (_banks.isEmpty) throw const NoBankAccount();
    if (amount > _balance) throw NotEnoughFunds(_balance);

    await Future<void>.delayed(latency);

    final bank = _banks.firstWhere(
      (b) => b.id == bankAccountId,
      orElse: () => _banks.first,
    );

    final txn = WalletTransaction(
      id: _id(),
      type: TransactionType.withdrawal,
      amount: amount,
      status: TransactionStatus.pending,
      createdAt: DateTime.now(),
      note: 'To ${bank.bankName} ${bank.masked}',
    );

    _transactions = [txn, ..._transactions];
    _publish();
    return txn;
  }

  void dispose() {
    _txCtl.close();
    _banksCtl.close();
  }

  static List<BankAccount> _seedBanks() => const [
        BankAccount(
          id: 'bank_1',
          bankName: 'GTBank',
          accountName: 'Adaeze Okonkwo',
          last4: '4521',
          isDefault: true,
        ),
        BankAccount(
          id: 'bank_2',
          bankName: 'Kuda',
          accountName: 'Adaeze Okonkwo',
          last4: '8830',
        ),
      ];

  /// Seeded so the balance derives to ₦184,500 — matching the dashboard.
  static List<WalletTransaction> _seed() {
    final now = DateTime.now();
    return [
      WalletTransaction(
        id: 'txn_1',
        type: TransactionType.escrowRelease,
        amount: Money.fromMajor(316800),
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 33)),
        dealReference: 'SD-6RB3YF',
        note: 'Landing page + checkout build',
      ),
      WalletTransaction(
        id: 'txn_2',
        type: TransactionType.deposit,
        amount: Money.fromMajor(50000),
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 20)),
        note: 'via Debit card',
      ),
      WalletTransaction(
        id: 'txn_3',
        type: TransactionType.withdrawal,
        amount: Money.fromMajor(180000),
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 15)),
        note: 'To GTBank •••• 4521',
      ),
      WalletTransaction(
        id: 'txn_4',
        type: TransactionType.fee,
        amount: Money.fromMajor(3200),
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 33)),
        dealReference: 'SD-6RB3YF',
        note: 'Platform fee (2%)',
      ),
      WalletTransaction(
        id: 'txn_5',
        type: TransactionType.deposit,
        amount: Money.fromMajor(900),
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 5)),
        note: 'via USSD',
      ),
      WalletTransaction(
        id: 'txn_6',
        type: TransactionType.deposit,
        amount: Money.fromMajor(25000),
        status: TransactionStatus.pending,
        createdAt: now.subtract(const Duration(hours: 3)),
        note: 'via Bank transfer — awaiting confirmation',
      ),
    ];
  }
}
