import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';
import 'legal_document_page.dart';

/// Inline, tappable "Terms" and "Privacy Policy" links.
///
/// Owns its [TapGestureRecognizer]s and disposes them. A `TextSpan` recognizer
/// is not disposed by the framework: build one inside a `StatelessWidget` and
/// every rebuild leaks another, quietly, forever.
///
/// Rendering these as blue text without a recognizer — which is what SafeDeal
/// shipped before — is worse than plain text. It teaches the user that our
/// links are broken, on the one screen where we ask them to accept a contract.
class SdLegalLinks extends StatefulWidget {
  const SdLegalLinks({
    required this.leading,
    this.trailing = '.',
    this.textAlign = TextAlign.center,
    this.style,
    this.linkColor,
    super.key,
  });

  /// The sentence before the links, e.g. `By continuing you agree to our `.
  /// Keep the trailing space; this widget does not add one.
  final String leading;

  final String trailing;
  final TextAlign textAlign;
  final TextStyle? style;

  /// Defaults to the theme's link colour. Pass white over photos.
  final Color? linkColor;

  @override
  State<SdLegalLinks> createState() => _SdLegalLinksState();
}

class _SdLegalLinksState extends State<SdLegalLinks> {
  late final TapGestureRecognizer _terms;
  late final TapGestureRecognizer _privacy;

  @override
  void initState() {
    super.initState();
    _terms = TapGestureRecognizer()..onTap = () => _open(LegalDocument.terms);
    _privacy = TapGestureRecognizer()
      ..onTap = () => _open(LegalDocument.privacy);
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  void _open(LegalDocument document) {
    if (!mounted) return;
    context.push(SdRoute.legal.forDocument(document.slug));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = widget.style ??
        SdType.bodySmall.copyWith(color: c.textTertiary, height: 1.5);

    final link = base.copyWith(
      color: widget.linkColor ?? c.textLink,
      fontWeight: FontWeight.w600,
      // Underlined, not just coloured. A blue word is a convention; an
      // underline is the only cue that survives a colourblind reader, a dark
      // theme, and a cheap screen in bright sun.
      decoration: TextDecoration.underline,
      decorationColor: widget.linkColor ?? c.textLink,
    );

    return Text.rich(
      TextSpan(
        text: widget.leading,
        children: [
          TextSpan(text: 'Terms', style: link, recognizer: _terms),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
          TextSpan(text: widget.trailing),
        ],
      ),
      textAlign: widget.textAlign,
      style: base,
    );
  }
}
