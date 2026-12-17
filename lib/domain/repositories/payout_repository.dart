import '../models/payment_method.dart';

sealed class PayoutFailure implements Exception {
  const PayoutFailure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The bank has no account with that number.
class AccountNotFound extends PayoutFailure {
  const AccountNotFound()
    : super('We could not find that account. Check the number and bank.');
}

/// The account exists but belongs to someone else.
///
/// Payouts only ever go to an account in the user's own name. Without this, a
/// scammer who takes over a seller's phone just adds their own account and
/// waits for the next release.
class NameMismatch extends PayoutFailure {
  const NameMismatch(this.accountName)
    : super(
        'This account is not in your name. You can only be paid into '
        'an account that is.',
      );
  final String accountName;
}

/// Only BVN-verified vendors have payout accounts. Buyers never need one:
/// a refund goes back to the account they paid from.
class NotVerifiedForPayouts extends PayoutFailure {
  const NotVerifiedForPayouts()
    : super('Verify with your BVN before adding a payout account.');
}

/// Removing it would leave nowhere to send a vendor's payment.
class LastPayoutAccount extends PayoutFailure {
  const LastPayoutAccount()
    : super(
        'Add another account before removing this one. SafeDeal needs '
        'somewhere to pay you.',
      );
}

class PayoutNetworkFailure extends PayoutFailure {
  const PayoutNetworkFailure()
    : super('We could not reach SafeDeal. Nothing was changed — try again.');
}

/// A bank SafeDeal can pay into. [code] is the payment partner's bank code.
class Bank {
  const Bank(this.code, this.name);
  final String code;
  final String name;
}

/// The bank accounts a vendor is paid into when a deal completes.
///
/// Buyers have none: a refund goes back to the account the buyer paid from, so
/// buyers never verify anything and refunds cannot be redirected.
///
/// This is not a wallet. Nothing is ever held here; these are only addresses.
abstract interface class PayoutRepository {
  Stream<List<BankAccount>> watchAccounts();

  Future<List<Bank>> listBanks();

  /// Looks up the name on an account, as the bank has it.
  ///
  /// Throws [AccountNotFound], [PayoutNetworkFailure].
  Future<String> resolveAccountName(String bankCode, String accountNumber);

  /// Saves an account after checking it is in the vendor's BVN-verified name.
  /// The first account becomes the default.
  ///
  /// Throws [NotVerifiedForPayouts], [AccountNotFound], [NameMismatch],
  /// [PayoutNetworkFailure].
  Future<BankAccount> addAccount(String bankCode, String accountNumber);

  Future<void> setDefault(String accountId);

  /// Throws [LastPayoutAccount]. Removing the default promotes the next one.
  Future<void> removeAccount(String accountId);
}

/// Whether the name a bank holds is the same person as [verifiedName].
///
/// Banks reorder names, add middle names, and shorten them to initials, so
/// this is not string equality. Every word of the verified name must appear in
/// the account name, either in full or as an initial: BVN "OKONKWO ADAEZE
/// CHIDINMA" matches account "OKONKWO ADAEZE C.".
///
/// At least two words must match in full, so initials can only stand in for
/// extra names. "ADAEZE O." does not match "Adaeze Okonkwo", and a lone first
/// name cannot match a stranger who shares it.
bool namesMatch(String verifiedName, String accountName) {
  List<String> tokens(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z\s-]'), ' ')
      .split(RegExp(r'[\s-]+'))
      .where((w) => w.isNotEmpty)
      .toList();

  final verified = tokens(verifiedName).where((w) => w.length > 1).toSet();
  if (verified.length < 2) return false;

  final account = tokens(accountName);
  final fullWords = account.where((w) => w.length > 1).toSet();
  // Each initial can stand in for one name only.
  final initials = account.where((w) => w.length == 1).toList();

  var fullMatches = 0;
  for (final word in verified) {
    if (fullWords.contains(word)) {
      fullMatches++;
    } else if (!initials.remove(word[0])) {
      return false;
    }
  }
  return fullMatches >= 2;
}
