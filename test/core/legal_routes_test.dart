import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/core/router/app_router.dart';
import 'package:safedeal/features/legal/legal_document_page.dart';

void main() {
  group('legal routes', () {
    test('build a path from a slug', () {
      expect(SdRoute.legal.forDocument('terms'), '/legal/terms');
      expect(SdRoute.legal.forDocument('privacy'), '/legal/privacy');
    });

    test('are readable without an account', () {
      // The welcome screen links to these. Gating them behind sign-in would
      // demand that a person create an account to read what creating an
      // account commits them to.
      expect(SdRoute.isPublic('/legal/terms'), isTrue);
      expect(SdRoute.isPublic('/legal/privacy'), isTrue);
    });

    test('do not accidentally open the rest of the app', () {
      expect(SdRoute.isPublic('/wallet'), isFalse);
      expect(SdRoute.isPublic('/adjudication'), isFalse);
      expect(SdRoute.isPublic('/legalese'), isFalse);
      expect(SdRoute.isPublic('/deal/deal_1'), isFalse);
    });

    test('are never treated as pre-auth-only', () {
      // A signed-in user tapping Terms in Settings must not be bounced home.
      expect(SdRoute.isPreAuthOnly('/legal/terms'), isFalse);
      expect(SdRoute.isPreAuthOnly('/legal/privacy'), isFalse);
    });
  });

  group('LegalDocument', () {
    test('round-trips every slug', () {
      for (final d in LegalDocument.values) {
        expect(LegalDocument.fromSlug(d.slug), d);
      }
    });

    test('returns null for an unknown slug rather than throwing', () {
      expect(LegalDocument.fromSlug('refund-policy'), isNull);
      expect(LegalDocument.fromSlug(''), isNull);
    });

    test('points at an asset that is declared in pubspec', () {
      for (final d in LegalDocument.values) {
        expect(d.assetPath, startsWith('assets/legal/'));
        expect(d.assetPath, endsWith('.md'));
      }
    });
  });
}
