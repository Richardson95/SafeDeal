import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_auth_repository.dart';
import 'package:safedeal/domain/repositories/auth_repository.dart';

void main() {
  late FakeAuthRepository repo;

  setUp(() => repo = FakeAuthRepository(latency: Duration.zero));
  tearDown(() => repo.dispose());

  group('requesting a reset', () {
    test('does not reveal whether the account exists', () async {
      // Both must resolve the same way. A real address and an unknown one are
      // indistinguishable to the caller — that is the whole point.
      await expectLater(
        repo.requestPasswordReset(FakeAuthRepository.demoEmail),
        completes,
      );
      await expectLater(
        repo.requestPasswordReset('stranger@nowhere.example'),
        completes,
      );
    });

    test('is rate limited to stop email spam', () async {
      for (var i = 0; i < 5; i++) {
        await repo.requestPasswordReset('someone@example.com');
      }
      expect(
        () => repo.requestPasswordReset('someone@example.com'),
        throwsA(isA<TooManyAttempts>()),
      );
    });
  });

  group('completing a reset', () {
    test('succeeds with the right code and a strong password', () async {
      await repo.requestPasswordReset(FakeAuthRepository.demoEmail);
      await expectLater(
        repo.completePasswordReset(
          code: FakeAuthRepository.devOtp,
          newPassword: 'BrandNew@2026',
        ),
        completes,
      );
    });

    test('does not sign the user in', () async {
      await repo.requestPasswordReset(FakeAuthRepository.demoEmail);
      await repo.completePasswordReset(
        code: FakeAuthRepository.devOtp,
        newPassword: 'BrandNew@2026',
      );
      // A reset proves you can read the email. It is not a session.
      expect(repo.currentUser, isNull);
    });

    test('rejects the wrong code', () async {
      await repo.requestPasswordReset(FakeAuthRepository.demoEmail);
      expect(
        () => repo.completePasswordReset(
          code: '000000',
          newPassword: 'BrandNew@2026',
        ),
        throwsA(isA<InvalidOtp>()),
      );
    });

    test('a reset for an unknown account has no working code', () async {
      // The request "succeeds" (no oracle), but there is no valid code behind
      // it. The correct dev code must still be rejected — otherwise guessing
      // the code would confirm the account does not exist.
      await repo.requestPasswordReset('stranger@nowhere.example');
      expect(
        () => repo.completePasswordReset(
          code: FakeAuthRepository.devOtp,
          newPassword: 'BrandNew@2026',
        ),
        throwsA(isA<InvalidOtp>()),
      );
    });

    test('a code that was never requested is rejected', () async {
      expect(
        () => repo.completePasswordReset(
          code: FakeAuthRepository.devOtp,
          newPassword: 'BrandNew@2026',
        ),
        throwsA(isA<InvalidOtp>()),
      );
    });

    test('re-checks password strength on the server side', () async {
      await repo.requestPasswordReset(FakeAuthRepository.demoEmail);
      expect(
        () => repo.completePasswordReset(
          code: FakeAuthRepository.devOtp,
          newPassword: 'short',
        ),
        throwsA(isA<WeakPassword>()),
      );
    });

    test('throttles code guessing', () async {
      await repo.requestPasswordReset(FakeAuthRepository.demoEmail);
      for (var i = 0; i < 5; i++) {
        try {
          await repo.completePasswordReset(
            code: '000000',
            newPassword: 'BrandNew@2026',
          );
        } on InvalidOtp {
          // expected
        }
      }
      expect(
        () => repo.completePasswordReset(
          code: FakeAuthRepository.devOtp,
          newPassword: 'BrandNew@2026',
        ),
        throwsA(isA<TooManyAttempts>()),
      );
    });
  });
}
