import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../design_system/design_system.dart';

/// The legal documents SafeDeal ships.
///
/// Loaded from `assets/legal/` rather than hardcoded, so that counsel can edit
/// prose without touching Dart, and so the same text can be lifted verbatim onto
/// the marketing site.
enum LegalDocument {
  terms('terms', 'Terms of Service'),
  privacy('privacy', 'Privacy Policy');

  const LegalDocument(this.slug, this.title);

  final String slug;
  final String title;

  String get assetPath => 'assets/legal/$slug.md';

  static LegalDocument? fromSlug(String slug) {
    for (final d in values) {
      if (d.slug == slug) return d;
    }
    return null;
  }
}

class LegalDocumentPage extends StatefulWidget {
  const LegalDocumentPage({required this.document, super.key});

  final LegalDocument document;

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  late final Future<String> _source =
      rootBundle.loadString(widget.document.assetPath);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(widget.document.title),
      ),
      body: FutureBuilder<String>(
        future: _source,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: SdBanner.danger(
                context,
                'We could not open this document.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding:
                const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.giant),
            children: [
              // Unmissable, and deliberately not dismissible. Nobody should
              // mistake scaffolding prose for terms a lawyer has approved.
              SdBanner.warning(
                context,
                'This document is a placeholder pending review by counsel. It '
                'is not a legal agreement and does not bind you or SafeDeal.',
                title: 'Draft — not legally binding',
              ),
              Gap.h24,
              ..._MarkdownLite.render(context, snapshot.data!),
              Gap.h32,
              Divider(color: c.border),
              Gap.h16,
              Text(
                'SafeDeal 0.1.0',
                textAlign: TextAlign.center,
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A deliberately small Markdown subset: headings, paragraphs, bullets, bold,
/// and italic emphasis on its own line.
///
/// A full Markdown package would pull in a parser, an HTML renderer, and a
/// syntax highlighter to display two documents that only ever use four
/// constructs. This is the whole grammar these files are allowed to use, and
/// anything outside it renders as an ordinary paragraph rather than breaking.
abstract final class _MarkdownLite {
  static List<Widget> render(BuildContext context, String source) {
    final c = context.colors;
    final widgets = <Widget>[];

    for (final rawLine in source.split('\n')) {
      final line = rawLine.trimRight();

      if (line.isEmpty) continue;

      if (line.startsWith('# ')) {
        widgets
          ..add(Gap.h8)
          ..add(
            Text(
              line.substring(2),
              style: SdType.displayMedium.copyWith(color: c.textPrimary),
            ),
          )
          ..add(Gap.h8);
        continue;
      }

      if (line.startsWith('## ')) {
        widgets
          ..add(Gap.h24)
          ..add(
            Text(
              line.substring(3),
              style: SdType.titleLarge.copyWith(color: c.textPrimary),
            ),
          )
          ..add(Gap.h8);
        continue;
      }

      // `_italic on its own line_` — used for the "Last updated" stamp.
      if (line.startsWith('_') && line.endsWith('_') && line.length > 2) {
        widgets.add(
          Text(
            line.substring(1, line.length - 1),
            style: SdType.bodySmall.copyWith(
              color: c.textTertiary,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
        continue;
      }

      if (line.startsWith('- ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(left: Gap.sm, bottom: Gap.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: Gap.md),
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.textTertiary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(child: _paragraph(context, line.substring(2))),
              ],
            ),
          ),
        );
        continue;
      }

      widgets
        ..add(_paragraph(context, line))
        ..add(Gap.h12);
    }

    return widgets;
  }

  /// Splits on `**bold**` and renders the rest as body text.
  static Widget _paragraph(BuildContext context, String text) {
    final c = context.colors;
    final base = SdType.bodyMedium.copyWith(
      color: c.textSecondary,
      height: 1.6,
    );

    final spans = <TextSpan>[];
    // Non-greedy so `**a** and **b**` yields two bold runs, not one long one.
    final pattern = RegExp(r'\*\*(.+?)\*\*');
    var index = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > index) {
        spans.add(TextSpan(text: text.substring(index, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: base.copyWith(
            color: c.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      index = match.end;
    }
    if (index < text.length) spans.add(TextSpan(text: text.substring(index)));

    return Text.rich(TextSpan(children: spans), style: base);
  }
}
