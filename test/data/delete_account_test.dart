import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_auth_repository.dart';
import 'package:safedeal/domain/repositories/auth_repository.dart';

void main() {
  late FakeAuthRepository repo;

  setUp(() async {
    repo = FakeAuthRepository(latency: Duration.zero);
    await repo.signInWithEmail(
      email: FakeAuthRepository.demoEmail,
      password: FakeAuthRepository.demoPassword,
    );
  });
  tearDown(() => repo.dispose());

  test('refuses the wrong password and keeps the account', () async {
    await expectLater(
      repo.deleteAccount(password: 'wrong-password'),
      throwsA(isA<InvalidCredentials>()),
    );
    expect(repo.currentUser, isNotNull);
  });

  test('deleting signs out', () async {
    await repo.deleteAccount(password: FakeAuthRepository.demoPassword);
    expect(repo.currentUser, isNull);
  });

  test('a deleted account cannot sign in again', () async {
    await repo.deleteAccount(password: FakeAuthRepository.demoPassword);
    await expectLater(
      repo.signInWithEmail(
        email: FakeAuthRepository.demoEmail,
        password: FakeAuthRepository.demoPassword,
      ),
      throwsA(isA<InvalidCredentials>()),
    );
  });

  test('a freshly signed-up account can delete itself', () async {
    await repo.signOut();
    await repo.signUp(
      fullName: 'Tunde Bakare',
      email: 'tunde@example.com',
      phone: '+2348031112222',
      password: 'Tunde@1234',
    );
    await repo.verifyOtp(FakeAuthRepository.devOtp);
    await repo.deleteAccount(password: 'Tunde@1234');
    expect(repo.currentUser, isNull);
  });

  test('signed out: there is nothing to delete', () async {
    await repo.signOut();
    await expectLater(
      repo.deleteAccount(password: FakeAuthRepository.demoPassword),
      throwsA(isA<SessionExpired>()),
    );
  });
}
