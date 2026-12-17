import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_payout_repository.dart';
import 'package:safedeal/domain/repositories/payout_repository.dart';

void main() {
  group('namesMatch', () {
    test('accepts the bank\'s reordered, capitalised form', () {
      expect(namesMatch('Adaeze Okonkwo', 'OKONKWO ADAEZE'), isTrue);
    });

    test('accepts an extra middle name or initial on the account', () {
      expect(namesMatch('Adaeze Okonkwo', 'OKONKWO ADAEZE C.'), isTrue);
      expect(namesMatch('Adaeze Okonkwo', 'Okonkwo Adaeze Chidinma'), isTrue);
    });

    test('accepts an initial for a middle name the BVN has in full', () {
      expect(
        namesMatch('OKONKWO ADAEZE CHIDINMA', 'OKONKWO ADAEZE C.'),
        isTrue,
      );
      expect(namesMatch('OKONKWO ADAEZE CHIDINMA', 'C. ADAEZE OKONKWO'), isTrue);
    });

    test('rejects an initial that does not fit the middle name', () {
      expect(
        namesMatch('OKONKWO ADAEZE CHIDINMA', 'OKONKWO ADAEZE N.'),
        isFalse,
      );
    });

    test('initials cannot replace the first name or surname', () {
      expect(namesMatch('Adaeze Okonkwo', 'ADAEZE O.'), isFalse);
      expect(namesMatch('OKONKWO ADAEZE CHIDINMA', 'OKONKWO A. C.'), isFalse);
    });

    test('one initial cannot stand in for two names', () {
      expect(
        namesMatch('OKONKWO ADAEZE CHIDINMA CHIOMA', 'OKONKWO ADAEZE C.'),
        isFalse,
      );
      expect(
        namesMatch('OKONKWO ADAEZE CHIDINMA CHIOMA', 'OKONKWO ADAEZE C. C.'),
        isTrue,
      );
    });

    test('rejects a different person', () {
      expect(namesMatch('Adaeze Okonkwo', 'CHINEDU EMEKA EZE'), isFalse);
    });

    test('rejects a shared first name with a different surname', () {
      expect(namesMatch('Adaeze Okonkwo', 'ADAEZE NWOSU'), isFalse);
    });

    test('a single-word name can never match', () {
      expect(namesMatch('Adaeze', 'ADAEZE OKONKWO'), isFalse);
    });
  });

  group('FakePayoutRepository', () {
    late FakePayoutRepository repo;

    setUp(() {
      repo = FakePayoutRepository(latency: Duration.zero)
        ..userId = 'usr_new'
        ..verifiedName = 'Tunde Bakare'
        ..canReceivePayouts = true;
    });

    test('refuses a vendor who is not BVN-verified', () {
      repo.canReceivePayouts = false;
      expect(
        () => repo.addAccount('058', '0123454321'),
        throwsA(isA<NotVerifiedForPayouts>()),
      );
    });

    test('a new user starts with no accounts', () async {
      expect(await repo.watchAccounts().first, isEmpty);
    });

    test('the first account added becomes the default', () async {
      final a = await repo.addAccount('058', '0123454321');
      expect(a.isDefault, isTrue);
      expect(a.last4, '4321');
      expect(a.accountName, 'BAKARE TUNDE');
    });

    test('refuses an account in someone else\'s name', () {
      expect(
        () => repo.addAccount('058', '0123459999'),
        throwsA(isA<NameMismatch>()),
      );
    });

    test('refuses an account that does not exist', () {
      expect(
        () => repo.addAccount('058', '0123450000'),
        throwsA(isA<AccountNotFound>()),
      );
    });

    test('will not remove the only account', () async {
      final a = await repo.addAccount('058', '0123454321');
      expect(() => repo.removeAccount(a.id), throwsA(isA<LastPayoutAccount>()));
    });

    test('removing the default promotes the next account', () async {
      final first = await repo.addAccount('058', '0123454321');
      final second = await repo.addAccount('50211', '9876541234');
      expect(second.isDefault, isFalse);

      await repo.removeAccount(first.id);
      final left = await repo.watchAccounts().first;
      expect(left.single.id, second.id);
      expect(left.single.isDefault, isTrue);
    });

    test('setDefault leaves exactly one default', () async {
      await repo.addAccount('058', '0123454321');
      final second = await repo.addAccount('50211', '9876541234');
      await repo.setDefault(second.id);

      final all = await repo.watchAccounts().first;
      expect(all.where((a) => a.isDefault).single.id, second.id);
    });
  });
}
