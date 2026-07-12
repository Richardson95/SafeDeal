import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_auth_repository.dart';
import 'package:safedeal/domain/repositories/auth_repository.dart';

void main() {
  late FakeAuthRepository repo;

  setUp(() => repo = FakeAuthRepository(latency: Duration.zero));
  tearDown(() => repo.dispose());

  Future<void> signIn() => repo.signInWithEmail(
        email: FakeAuthRepository.demoEmail,
        password: FakeAuthRepository.demoPassword,
      );

  test('succeeds with the right current password and a strong new one',
      () async {
    await signIn();
    await expectLater(
      repo.changePassword(
        currentPassword: FakeAuthRepository.demoPassword,
        newPassword: 'BrandNew@2026',
      ),
      completes,
    );
  });

  test('requires a session', () async {
    // Not signed in — changing a password you cannot prove you own is not a
    // thing the app should let happen.
    expect(
      () => repo.changePassword(
        currentPassword: FakeAuthRepository.demoPassword,
        newPassword: 'BrandNew@2026',
      ),
      throwsA(isA<SessionExpired>()),
    );
  });

  test('rejects a wrong current password', () async {
    await signIn();
    expect(
      () => repo.changePassword(
        currentPassword: 'not-my-password',
        newPassword: 'BrandNew@2026',
      ),
      throwsA(isA<InvalidCredentials>()),
    );
  });

  test('refuses to set the same password again', () async {
    await signIn();
    expect(
      () => repo.changePassword(
        currentPassword: FakeAuthRepository.demoPassword,
        newPassword: FakeAuthRepository.demoPassword,
      ),
      throwsA(isA<WeakPassword>()),
    );
  });

  test('re-checks strength on the server side', () async {
    await signIn();
    expect(
      () => repo.changePassword(
        currentPassword: FakeAuthRepository.demoPassword,
        newPassword: 'short',
      ),
      throwsA(isA<WeakPassword>()),
    );
  });

  test('does not sign the user out', () async {
    await signIn();
    await repo.changePassword(
      currentPassword: FakeAuthRepository.demoPassword,
      newPassword: 'BrandNew@2026',
    );
    // Changing your own password on your own device keeps you signed in here.
    expect(repo.currentUser, isNotNull);
  });
}
