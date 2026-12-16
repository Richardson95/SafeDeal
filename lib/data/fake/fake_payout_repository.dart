import 'dart:async';

import '../../domain/models/payment_method.dart';
import '../../domain/repositories/payout_repository.dart';

/// In-memory [PayoutRepository].
///
/// Account-name lookup is simulated. For any 10-digit number the "bank" says
/// the account belongs to the signed-in user, except:
///   * a number ending `0000` does not exist ([AccountNotFound]);
///   * a number ending `9999` belongs to someone else ([NameMismatch]).
///
/// In production the lookup is the payment partner's account-resolve call, and
/// the name check runs on the server against the BVN-verified name, never
/// against a name the client sends.
class FakePayoutRepository implements PayoutRepository {
  FakePayoutRepository({this.latency = const Duration(milliseconds: 600)});

  final Duration latency;
  final _ctl = StreamController<List<BankAccount>>.broadcast();

  /// Accounts per user, so a fresh sign-up does not inherit the demo user's.
  final Map<String, List<BankAccount>> _byUser = {
    'usr_demo': const [
      BankAccount(
        id: 'bank_1',
        bankName: 'GTBank',
        accountName: 'OKONKWO ADAEZE',
        last4: '4521',
        isDefault: true,
      ),
    ],
  };

  /// Mirrors the signed-in user. Set by the provider; see `providers.dart`.
  String? userId;
  String verifiedName = '';
  bool canReceivePayouts = false;

  int _seq = 0;

  List<BankAccount> get _mine => _byUser[userId] ?? const [];

  set _mine(List<BankAccount> accounts) {
    final id = userId;
    if (id == null) return;
    _byUser[id] = List.unmodifiable(accounts);
    if (!_ctl.isClosed) _ctl.add(_byUser[id]!);
  }

  /// Re-emits after the signed-in user changes.
  void publish() {
    if (!_ctl.isClosed) _ctl.add(_mine);
  }

  @override
  Stream<List<BankAccount>> watchAccounts() async* {
    yield _mine;
    yield* _ctl.stream;
  }

  @override
  Future<List<Bank>> listBanks() async => banks;

  @override
  Future<String> resolveAccountName(
    String bankCode,
    String accountNumber,
  ) async {
    await Future<void>.delayed(latency);
    if (!RegExp(r'^\d{10}$').hasMatch(accountNumber) ||
        accountNumber.endsWith('0000') ||
        !banks.any((b) => b.code == bankCode)) {
      throw const AccountNotFound();
    }
    if (accountNumber.endsWith('9999')) return 'CHINEDU EMEKA EZE';

    // Banks hold names surname-first and in capitals.
    final parts = verifiedName.trim().split(RegExp(r'\s+'));
    return [
      parts.last,
      ...parts.take(parts.length - 1),
    ].join(' ').toUpperCase();
  }

  @override
  Future<BankAccount> addAccount(String bankCode, String accountNumber) async {
    if (!canReceivePayouts) throw const NotVerifiedForPayouts();
    final name = await resolveAccountName(bankCode, accountNumber);
    if (!namesMatch(verifiedName, name)) throw NameMismatch(name);

    final last4 = accountNumber.substring(accountNumber.length - 4);
    final bank = banks.firstWhere((b) => b.code == bankCode);

    // Adding the same account twice just returns the one already saved.
    for (final a in _mine) {
      if (a.bankName == bank.name && a.last4 == last4) return a;
    }

    final account = BankAccount(
      id: 'bank_${DateTime.now().microsecondsSinceEpoch}_${_seq++}',
      bankName: bank.name,
      accountName: name,
      last4: last4,
      isDefault: _mine.isEmpty,
    );
    _mine = [..._mine, account];
    return account;
  }

  @override
  Future<void> setDefault(String accountId) async {
    await Future<void>.delayed(latency ~/ 2);
    _mine = [for (final a in _mine) a.copyWith(isDefault: a.id == accountId)];
  }

  @override
  Future<void> removeAccount(String accountId) async {
    await Future<void>.delayed(latency ~/ 2);
    if (_mine.length <= 1) throw const LastPayoutAccount();

    final removed = _mine.firstWhere((a) => a.id == accountId);
    final rest = _mine.where((a) => a.id != accountId).toList();
    if (removed.isDefault) rest[0] = rest[0].copyWith(isDefault: true);
    _mine = rest;
  }

  void dispose() => _ctl.close();

  /// Common Nigerian banks and fintechs, with Paystack bank codes. The real
  /// list comes from the payment partner at runtime.
  static const banks = [
    Bank('044', 'Access Bank'),
    Bank('023', 'Citibank'),
    Bank('050', 'Ecobank'),
    Bank('070', 'Fidelity Bank'),
    Bank('011', 'First Bank'),
    Bank('214', 'FCMB'),
    Bank('058', 'GTBank'),
    Bank('50211', 'Kuda'),
    Bank('50515', 'Moniepoint'),
    Bank('999992', 'OPay'),
    Bank('999991', 'PalmPay'),
    Bank('076', 'Polaris Bank'),
    Bank('101', 'Providus Bank'),
    Bank('221', 'Stanbic IBTC'),
    Bank('232', 'Sterling Bank'),
    Bank('032', 'Union Bank'),
    Bank('033', 'UBA'),
    Bank('035', 'Wema Bank'),
    Bank('057', 'Zenith Bank'),
  ];
}
