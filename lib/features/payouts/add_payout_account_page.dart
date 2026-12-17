import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/payout_repository.dart';
import 'payout_accounts_page.dart';

/// Add a bank account to be paid into.
///
/// The user picks a bank and types the 10-digit account number; the name on
/// the account is looked up and shown before anything is saved, and only an
/// account in the user's own name can be saved.
class AddPayoutAccountPage extends ConsumerStatefulWidget {
  const AddPayoutAccountPage({super.key});

  @override
  ConsumerState<AddPayoutAccountPage> createState() =>
      _AddPayoutAccountPageState();
}

class _AddPayoutAccountPageState extends ConsumerState<AddPayoutAccountPage> {
  final _number = TextEditingController();

  Bank? _bank;

  /// The name the bank returned, once looked up.
  String? _resolvedName;
  String? _lookupError;
  bool _resolving = false;
  bool _saving = false;

  /// Increments with every lookup, so a slow answer for an old number cannot
  /// overwrite the answer for the number now on screen.
  int _lookup = 0;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  bool get _matches =>
      _resolvedName != null &&
      namesMatch(
        ref.read(currentUserProvider)?.verifiedName ?? '',
        _resolvedName!,
      );

  Future<void> _maybeResolve() async {
    final bank = _bank;
    final number = _number.text;
    final id = ++_lookup;
    setState(() {
      _resolvedName = null;
      _lookupError = null;
      _resolving = bank != null && number.length == 10;
    });
    if (!_resolving) return;

    try {
      final name = await ref
          .read(payoutRepositoryProvider)
          .resolveAccountName(bank!.code, number);
      if (mounted && id == _lookup) setState(() => _resolvedName = name);
    } on PayoutFailure catch (e) {
      if (mounted && id == _lookup) setState(() => _lookupError = e.message);
    } finally {
      if (mounted && id == _lookup) setState(() => _resolving = false);
    }
  }

  Future<void> _pickBank() async {
    final banks = await ref.read(payoutRepositoryProvider).listBanks();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Bank>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BankPicker(banks: banks),
    );
    if (picked == null) return;
    _bank = picked;
    await _maybeResolve();
  }

  Future<void> _save() async {
    if (!await confirmIdentity(
      context,
      ref,
      'Confirm it is you before adding a payout account',
    )) {
      return;
    }

    setState(() => _saving = true);
    try {
      final account = await ref
          .read(payoutRepositoryProvider)
          .addAccount(_bank!.code, _number.text);
      if (!mounted) return;
      context.pop();
      SdSnack.success(
        context,
        account.isDefault
            ? 'You will be paid into ${account.bankName} ${account.masked}.'
            : 'Account added.',
      );
    } on PayoutFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = _resolvedName;

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Add bank account'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxl),
            children: [
              Text(
                'The account must be in the name on your BVN. SafeDeal never '
                'pays into anyone else\'s account.',
                style: SdType.bodyMedium.copyWith(color: c.textSecondary),
              ),
              Gap.h24,
              SdTile(
                title: _bank?.name ?? 'Choose your bank',
                icon: Icons.account_balance_rounded,
                trailing: Icon(
                  Icons.expand_more_rounded,
                  color: c.textTertiary,
                ),
                onTap: _pickBank,
              ),
              Gap.h16,
              SdTextField(
                label: 'Account number',
                hint: '10 digits',
                controller: _number,
                prefixIcon: Icons.pin_outlined,
                keyboardType: TextInputType.number,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: _lookupError,
                onChanged: (_) => _maybeResolve(),
              ),
              Gap.h16,
              if (_resolving)
                Row(
                  children: [
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    Gap.w12,
                    Text(
                      'Checking the account name…',
                      style: SdType.bodySmall.copyWith(color: c.textTertiary),
                    ),
                  ],
                )
              else if (name != null && _matches)
                SdBanner(
                  message: name,
                  title: 'Account name',
                  icon: Icons.verified_rounded,
                  background: c.successSubtle,
                  foreground: c.onSuccessSubtle,
                  borderColor: c.successBorder,
                )
              else if (name != null)
                SdBanner.danger(
                  context,
                  'This account belongs to $name. You can only be paid into '
                  'an account in your own name.',
                  title: 'Not your account',
                ),
              Gap.h32,
              SdButton(
                label: 'Save account',
                isLoading: _saving,
                onPressed: name != null && _matches ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankPicker extends StatefulWidget {
  const _BankPicker({required this.banks});

  final List<Bank> banks;

  @override
  State<_BankPicker> createState() => _BankPickerState();
}

class _BankPickerState extends State<_BankPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.banks
        .where((b) => b.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.xl,
                  Gap.sm,
                  Gap.xl,
                  Gap.sm,
                ),
                child: SdTextField(
                  label: 'Bank',
                  hint: 'Search banks',
                  prefixIcon: Icons.search_rounded,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final bank in shown)
                      ListTile(
                        title: Text(bank.name),
                        onTap: () => Navigator.of(context).pop(bank),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
