import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Uppercases and re-inserts the `SD-` prefix as the user types, so a reference
/// copied from WhatsApp in any casing resolves the same way.
class _ReferenceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (text.startsWith('SD')) text = text.substring(2);
    if (text.length > 6) text = text.substring(0, 6);

    final formatted = text.isEmpty ? '' : 'SD-$text';
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Look up a deal by the reference someone sent you.
class SearchDealPage extends ConsumerStatefulWidget {
  const SearchDealPage({super.key});

  @override
  ConsumerState<SearchDealPage> createState() => _SearchDealPageState();
}

class _SearchDealPageState extends ConsumerState<SearchDealPage> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;
  Deal? _result;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final reference = _controller.text.trim();
    // `SD-` plus six characters.
    if (reference.length < 9) {
      setState(() => _error = 'A reference looks like SD-7K2M9P.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });

    try {
      final deal =
          await ref.read(escrowRepositoryProvider).dealByReference(reference);
      if (mounted) setState(() => _result = deal);
    } on DealNotFound {
      if (mounted) {
        setState(
          () => _error = 'No deal with that reference. Check it and try again.',
        );
      }
    } on EscrowFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Find a deal'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
          children: [
            Text(
              'Enter the reference',
              style: SdType.headlineSmall.copyWith(color: c.textPrimary),
            ),
            Gap.h8,
            Text(
              'Every deal has a short code like SD-7K2M9P. Ask the other party '
              'for theirs.',
              style: SdType.bodyMedium.copyWith(color: c.textSecondary),
            ),
            Gap.h24,
            SdTextField(
              label: 'Deal reference',
              hint: 'SD-7K2M9P',
              controller: _controller,
              errorText: _error,
              autofocus: true,
              prefixIcon: Icons.tag_rounded,
              textInputAction: TextInputAction.search,
              inputFormatters: [_ReferenceFormatter()],
              onSubmitted: (_) => _search(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            Gap.h20,
            SdButton(
              label: 'Find deal',
              icon: Icons.search_rounded,
              isLoading: _busy,
              onPressed: _search,
            ),
            if (_result != null) ...[
              Gap.h32,
              Text(
                'FOUND',
                style: SdType.labelSmall.copyWith(color: c.textTertiary),
              ),
              Gap.h12,
              SdDealCard(
                deal: _result!,
                onTap: () => context.pushReplacement(
                  SdRoute.dealDetail.forDeal(_result!.id),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
