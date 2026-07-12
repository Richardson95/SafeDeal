import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../core/utils/validators.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/money.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Creating a deal is four decisions, one screen each.
///
/// A single long form would be faster to build and worse to use: each of these
/// steps changes what the others mean, and the review step exists so that
/// nobody agrees to a fee split they never read.
class CreateDealPage extends ConsumerStatefulWidget {
  const CreateDealPage({super.key});

  @override
  ConsumerState<CreateDealPage> createState() => _CreateDealPageState();
}

class _CreateDealPageState extends ConsumerState<CreateDealPage> {
  final _pageController = PageController();
  int _step = 0;

  // Step 1 — role and category.
  bool _isBuyer = true;
  DealCategory _category = DealCategory.physicalGoods;

  // Step 2 — what.
  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _titleError;
  String? _descriptionError;

  // Step 3 — how much.
  final _amountText = TextEditingController();
  Money? _amount;
  String? _amountError;
  FeePayer _feePayer = FeePayer.buyer;

  // Step 4 — with whom.
  final _contact = TextEditingController();
  String? _contactError;
  int _inspectionDays = 3;

  bool _busy = false;

  static const _stepLabels = [
    'Your role',
    'What is the deal',
    'How much',
    'With whom',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _title.dispose();
    _description.dispose();
    _amountText.dispose();
    _contact.dispose();
    super.dispose();
  }

  Money? get _limit =>
      ref.read(currentUserProvider)?.verification.singleDealLimit;

  bool _validateStep() {
    switch (_step) {
      case 0:
        return true;
      case 1:
        final t = Validate.notEmpty(_title.text, 'a short title');
        final d = _description.text.trim().length < 20
            ? 'Describe what is being exchanged, in at least 20 characters. '
                'This is what a dispute agent reads first.'
            : null;
        setState(() {
          _titleError = t;
          _descriptionError = d;
        });
        return t == null && d == null;
      case 2:
        final amount = _amount;
        String? err;
        if (amount == null || amount.isZero) {
          err = 'Enter the agreed amount';
        } else if (_limit != null && amount > _limit!) {
          err = 'Above your ${_limit!.formatTidy()} limit. '
              'Verify your identity to raise it.';
        }
        setState(() => _amountError = err);
        return err == null;
      case 3:
        final v = _contact.text.trim();
        final err = v.isEmpty
            ? "Enter the other party's email or phone number"
            : (Validate.email(v) != null && Validate.nigerianPhone(v) != null)
                ? 'Enter a valid email address or Nigerian phone number'
                : null;
        setState(() => _contactError = err);
        return err == null;
      default:
        return true;
    }
  }

  void _next() {
    if (!_validateStep()) return;
    if (_step == _stepLabels.length - 1) {
      _showReview();
    } else {
      setState(() => _step++);
      _pageController.nextPage(duration: Motion.normal, curve: Motion.easeOut);
    }
  }

  void _back() {
    if (_step == 0) {
      context.pop();
    } else {
      setState(() => _step--);
      _pageController.previousPage(
        duration: Motion.normal,
        curve: Motion.easeOut,
      );
    }
  }

  Future<void> _showReview() async {
    final amount = _amount!;
    final fee = amount.percentageOf(Deal.defaultFeeBasisPoints);

    // Restate the exact figures, computed the same way the Deal will compute
    // them. A review screen that recalculates by hand is a review screen that
    // will eventually disagree with the deal it created.
    final buyerPays = switch (_feePayer) {
      FeePayer.buyer => amount + fee,
      FeePayer.seller => amount,
      FeePayer.split => amount + fee.allocate(2).first,
    };
    final sellerGets = switch (_feePayer) {
      FeePayer.buyer => amount,
      FeePayer.seller => amount - fee,
      FeePayer.split => amount - fee.allocate(2).last,
    };

    final ok = await SdConfirmSheet.show(
      context,
      title: 'Create this deal?',
      message:
          'We will send the terms to ${_contact.text.trim()}. Nothing moves '
          'until they accept and the buyer deposits.',
      confirmLabel: 'Send the terms',
      icon: Icons.handshake_rounded,
      details: [
        ('Amount', amount.formatTidy()),
        ('Platform fee (2%)', fee.formatTidy()),
        ('Buyer pays', buyerPays.formatTidy()),
        ('Seller receives', sellerGets.formatTidy()),
      ],
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      final deal = await ref.read(escrowRepositoryProvider).createDeal(
            DealDraft(
              title: _title.text.trim(),
              description: _description.text.trim(),
              category: _category,
              amount: amount,
              counterpartyContact: _contact.text.trim(),
              currentUserIsBuyer: _isBuyer,
              feePayer: _feePayer,
              inspectionWindow: Duration(days: _inspectionDays),
            ),
          );
      if (!mounted) return;
      // Replace rather than push: backing out of a freshly created deal into
      // the wizard that created it would invite a duplicate.
      context.pushReplacement(SdRoute.dealDetail.forDeal(deal.id));
      SdSnack.success(context, 'Deal ${deal.reference} created.');
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _back),
          title: const Text('New deal'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
                child: SdWizardProgress(
                  step: _step,
                  total: _stepLabels.length,
                  label: _stepLabels[_step],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  // Steps validate on the way forward; a swipe would skip that.
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _RoleStep(
                      isBuyer: _isBuyer,
                      category: _category,
                      onRole: (v) => setState(() => _isBuyer = v),
                      onCategory: (v) => setState(() => _category = v),
                    ),
                    _WhatStep(
                      title: _title,
                      description: _description,
                      titleError: _titleError,
                      descriptionError: _descriptionError,
                      category: _category,
                      onChanged: () => setState(() {
                        _titleError = null;
                        _descriptionError = null;
                      }),
                    ),
                    _AmountStep(
                      controller: _amountText,
                      amount: _amount,
                      error: _amountError,
                      limit: _limit,
                      feePayer: _feePayer,
                      onAmount: (m) => setState(() {
                        _amount = m;
                        _amountError = null;
                      }),
                      onPreset: (m) => setState(() {
                        _amount = m;
                        _amountError = null;
                        _amountText.text = m.minorUnits ~/ 100 == 0
                            ? ''
                            : _grouped(m.minorUnits ~/ 100);
                      }),
                      onFeePayer: (f) => setState(() => _feePayer = f),
                    ),
                    _WhoStep(
                      contact: _contact,
                      error: _contactError,
                      isBuyer: _isBuyer,
                      inspectionDays: _inspectionDays,
                      onChanged: () => setState(() => _contactError = null),
                      onInspection: (d) => setState(() => _inspectionDays = d),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  border: Border(
                    top: BorderSide(color: context.colors.border),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.xl,
                    Gap.md,
                    Gap.xl,
                    Gap.md,
                  ),
                  child: SdButton(
                    label: _step == _stepLabels.length - 1
                        ? 'Review the deal'
                        : 'Continue',
                    trailingIcon: _step == _stepLabels.length - 1
                        ? null
                        : Icons.arrow_forward_rounded,
                    isLoading: _busy,
                    onPressed: _next,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _grouped(int major) {
    final s = major.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody({required this.title, required this.hint, required this.children});

  final String title;
  final String hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xxxl),
      children: [
        Text(title, style: SdType.headlineSmall.copyWith(color: c.textPrimary)),
        Gap.h8,
        Text(hint, style: SdType.bodyMedium.copyWith(color: c.textSecondary)),
        Gap.h24,
        ...children,
      ],
    );
  }
}

class _RoleStep extends StatelessWidget {
  const _RoleStep({
    required this.isBuyer,
    required this.category,
    required this.onRole,
    required this.onCategory,
  });

  final bool isBuyer;
  final DealCategory category;
  final ValueChanged<bool> onRole;
  final ValueChanged<DealCategory> onCategory;

  @override
  Widget build(BuildContext context) {
    return _StepBody(
      title: 'Are you buying\nor selling?',
      hint: 'This decides who deposits the money and who delivers.',
      children: [
        SdSelectCard(
          title: "I'm buying",
          subtitle: 'I pay into escrow and receive the goods or service.',
          icon: Icons.shopping_bag_outlined,
          selected: isBuyer,
          onTap: () => onRole(true),
        ),
        Gap.h12,
        SdSelectCard(
          title: "I'm selling",
          subtitle: 'I deliver, and get paid once the buyer confirms.',
          icon: Icons.storefront_outlined,
          selected: !isBuyer,
          onTap: () => onRole(false),
        ),
        Gap.h32,
        Text(
          'WHAT KIND OF DEAL',
          style: SdType.labelSmall.copyWith(color: context.colors.textTertiary),
        ),
        Gap.h12,
        for (final cat in DealCategory.values) ...[
          SdSelectCard(
            title: cat.label,
            subtitle: cat.hint,
            selected: category == cat,
            onTap: () => onCategory(cat),
          ),
          Gap.h8,
        ],
      ],
    );
  }
}

class _WhatStep extends StatelessWidget {
  const _WhatStep({
    required this.title,
    required this.description,
    required this.titleError,
    required this.descriptionError,
    required this.category,
    required this.onChanged,
  });

  final TextEditingController title;
  final TextEditingController description;
  final String? titleError;
  final String? descriptionError;
  final DealCategory category;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return _StepBody(
      title: 'What exactly\nis being exchanged?',
      hint: 'Be specific. This description is the contract.',
      children: [
        SdTextField(
          label: 'Title',
          hint: switch (category) {
            DealCategory.physicalGoods => 'iPhone 15 Pro Max — 256GB',
            DealCategory.freelanceService => 'Brand identity & logo system',
            DealCategory.vehicle => 'Toyota Corolla 2015',
            DealCategory.realEstate => '2-bedroom flat, Lekki Phase 1',
            DealCategory.digitalProduct => 'Next.js landing page build',
            DealCategory.construction => 'Boundary wall, phase 1',
            DealCategory.other => 'What are you agreeing on?',
          },
          controller: title,
          errorText: titleError,
          onChanged: (_) => onChanged(),
          textInputAction: TextInputAction.next,
          maxLength: 80,
        ),
        Gap.h20,
        SdTextField(
          label: 'Description',
          hint: 'Condition, colour, deadlines, what "done" looks like, who '
              'pays for delivery…',
          controller: description,
          errorText: descriptionError,
          onChanged: (_) => onChanged(),
          maxLines: 6,
          maxLength: 1000,
          helper: 'If this deal is ever disputed, our team reads this first.',
        ),
        Gap.h20,
        SdBanner.ai(
          context,
          'Deals with a specific, measurable description are resolved twice as '
          'fast when something goes wrong.',
          title: 'Write it like a contract',
        ),
      ],
    );
  }
}

class _AmountStep extends StatelessWidget {
  const _AmountStep({
    required this.controller,
    required this.amount,
    required this.error,
    required this.limit,
    required this.feePayer,
    required this.onAmount,
    required this.onPreset,
    required this.onFeePayer,
  });

  final TextEditingController controller;
  final Money? amount;
  final String? error;
  final Money? limit;
  final FeePayer feePayer;
  final ValueChanged<Money?> onAmount;
  final ValueChanged<Money> onPreset;
  final ValueChanged<FeePayer> onFeePayer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fee = amount?.percentageOf(Deal.defaultFeeBasisPoints);

    return _StepBody(
      title: 'How much\nis the deal worth?',
      hint: 'The agreed price, before our fee.',
      children: [
        SdMoneyField(
          controller: controller,
          onChanged: onAmount,
          errorText: error,
          maximum: limit,
          autofocus: true,
        ),
        Gap.h12,
        SdAmountPresets(onPick: onPreset),
        Gap.h32,
        Text(
          'WHO PAYS THE 2% FEE',
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h12,
        for (final payer in FeePayer.values) ...[
          SdSelectCard(
            title: payer.label,
            subtitle: fee == null
                ? null
                : switch (payer) {
                    FeePayer.buyer =>
                      'Buyer pays ${fee.formatTidy()} on top.',
                    FeePayer.seller =>
                      'Seller receives ${fee.formatTidy()} less.',
                    FeePayer.split =>
                      'Each side covers ${fee.allocate(2).first.formatTidy()}.',
                  },
            selected: feePayer == payer,
            onTap: () => onFeePayer(payer),
          ),
          Gap.h8,
        ],
        if (amount != null) ...[
          Gap.h16,
          SdBanner.escrow(
            context,
            'SafeDeal holds ${(switch (feePayer) {
              FeePayer.buyer => amount! + fee!,
              FeePayer.seller => amount!,
              FeePayer.split => amount! + fee!.allocate(2).first,
            }).formatTidy()} until the buyer confirms delivery.',
          ),
        ],
      ],
    );
  }
}

class _WhoStep extends StatelessWidget {
  const _WhoStep({
    required this.contact,
    required this.error,
    required this.isBuyer,
    required this.inspectionDays,
    required this.onChanged,
    required this.onInspection,
  });

  final TextEditingController contact;
  final String? error;
  final bool isBuyer;
  final int inspectionDays;
  final VoidCallback onChanged;
  final ValueChanged<int> onInspection;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return _StepBody(
      title: isBuyer ? 'Who are you\nbuying from?' : 'Who are you\nselling to?',
      hint: 'We will send them the terms. They do not need an account yet.',
      children: [
        SdTextField(
          label: 'Email or phone number',
          hint: 'seller@example.com or 0803 123 4567',
          controller: contact,
          errorText: error,
          onChanged: (_) => onChanged(),
          prefixIcon: Icons.person_add_alt_rounded,
          textInputAction: TextInputAction.done,
        ),
        Gap.h32,
        Text(
          'INSPECTION WINDOW',
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h8,
        Text(
          'How long the buyer has to check the goods before the payment '
          'releases automatically. This protects the seller from a buyer who '
          'simply never presses the button.',
          style: SdType.bodySmall.copyWith(color: c.textSecondary, height: 1.5),
        ),
        Gap.h16,
        Row(
          children: [
            for (final days in [1, 3, 7, 14]) ...[
              Expanded(
                child: GestureDetector(
                  onTap: () => onInspection(days),
                  child: AnimatedContainer(
                    duration: Motion.fast,
                    margin: const EdgeInsets.only(right: Gap.sm),
                    padding: const EdgeInsets.symmetric(vertical: Gap.md),
                    decoration: BoxDecoration(
                      color: inspectionDays == days
                          ? c.primarySubtle
                          : c.surface,
                      borderRadius: Radii.rSm,
                      border: Border.all(
                        color: inspectionDays == days ? c.primary : c.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$days',
                          style: SdType.amountMedium.copyWith(
                            color: inspectionDays == days
                                ? c.onPrimarySubtle
                                : c.textPrimary,
                          ),
                        ),
                        Text(
                          days == 1 ? 'day' : 'days',
                          style: SdType.bodySmall.copyWith(
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
