import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_auth_repository.dart';
import 'package:safedeal/data/fake/fake_payout_repository.dart';
import 'package:safedeal/domain/models/verification_level.dart';
import 'package:safedeal/domain/repositories/auth_repository.dart';
import 'package:safedeal/domain/repositories/payout_repository.dart';

/// Payouts are checked against the name on the BVN record, not the name typed
/// at sign-up. Otherwise someone could verify with their own BVN and be paid
/// into an account in any name they signed up under.
void main() {
  late FakeAuthRepository auth;

  Future<void> signUpAs(String name) async {
    await auth.signUp(
      fullName: name,
      email: 'tunde@example.com',
      phone: '+2348030000000',
      password: 'Strong@1234',
    );
    await auth.verifyOtp(FakeAuthRepository.devOtp);
  }

  IdentitySubmission bvn(String number) =>
      IdentitySubmission(bvn: number, selfieImagePath: '/tmp/selfie.jpg');

  setUp(() => auth = FakeAuthRepository(latency: Duration.zero));
  tearDown(() => auth.dispose());

  test('a new account has no verified name', () async {
    await signUpAs('Tunde Bakare');
    expect(auth.currentUser!.verifiedName, isNull);
  });

  test('BVN verification records the name on the BVN', () async {
    await signUpAs('Tunde Bakare');
    await auth.submitIdentityVerification(bvn('22212345678'));

    final user = auth.currentUser!;
    expect(user.verification, VerificationLevel.identity);
    expect(user.verifiedName, 'BAKARE TUNDE');
  });

  test('refuses a BVN in a different name from the account', () async {
    await signUpAs('Tunde Bakare');
    await expectLater(
      auth.submitIdentityVerification(
        bvn('2221234${FakeAuthRepository.otherPersonBvnSuffix}'),
      ),
      throwsA(isA<VerificationRejected>()),
    );

    final user = auth.currentUser!;
    expect(user.verification, VerificationLevel.basic);
    expect(user.verifiedName, isNull);
  });

  test('a verified name cannot be changed to someone else\'s', () async {
    await signUpAs('Tunde Bakare');
    await auth.submitIdentityVerification(bvn('22212345678'));

    await expectLater(
      auth.updateProfile(fullName: 'Chinedu Eze'),
      throwsA(isA<VerificationRejected>()),
    );
    expect(auth.currentUser!.fullName, 'Tunde Bakare');
  });

  test('payouts follow the BVN name, not the typed name', () async {
    final payouts = FakePayoutRepository(latency: Duration.zero)
      ..userId = 'usr_new'
      ..verifiedName = 'BAKARE TUNDE'
      ..canReceivePayouts = true;
    addTearDown(payouts.dispose);

    // In the BVN holder's name: accepted.
    final a = await payouts.addAccount('058', '0123454321');
    expect(namesMatch('BAKARE TUNDE', a.accountName), isTrue);

    // In someone else's name, whatever the account was signed up as: refused.
    await expectLater(
      payouts.addAccount('058', '0123459999'),
      throwsA(isA<NameMismatch>()),
    );
  });
}
