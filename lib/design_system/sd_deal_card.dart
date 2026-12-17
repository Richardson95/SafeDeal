import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/deal.dart';
import '../domain/models/deal_status.dart';
import 'sd_amount.dart';
import 'sd_card.dart';
import 'sd_status_pill.dart';
import 'sd_trust.dart';

extension _CategoryIcon on DealCategory {
  IconData get icon => switch (this) {
        DealCategory.physicalGoods => Icons.inventory_2_rounded,
        DealCategory.freelanceService => Icons.design_services_rounded,
        DealCategory.vehicle => Icons.directions_car_rounded,
        DealCategory.realEstate => Icons.apartment_rounded,
        DealCategory.construction => Icons.construction_rounded,
        DealCategory.other => Icons.handshake_rounded,
      };

  /// Each category gets its own tint, so a list reads at a glance instead of
  /// as a column of identical grey boxes.
  (Color, Color) tint(SdColors c) => switch (this) {
        DealCategory.physicalGoods => (c.infoSubtle, c.onInfoSubtle),
        DealCategory.freelanceService => (c.aiSubtle, c.onAiSubtle),
        DealCategory.vehicle => (c.warningSubtle, c.onWarningSubtle),
        DealCategory.realEstate => (c.secondarySubtle, c.onSecondarySubtle),
        DealCategory.construction => (c.accentSubtle, c.onAccentSubtle),
        DealCategory.other => (c.primarySubtle, c.onPrimarySubtle),
      };
}

/// One deal in a list.
///
/// Answers, in order, the three questions a user actually has: *what is this*,
/// *what state is my money in*, and *who am I dealing with*. Anything else is
/// pushed to the detail screen.
class SdDealCard extends StatelessWidget {
  const SdDealCard({required this.deal, this.onTap, super.key});

  final Deal deal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final other = deal.counterparty;
    final disputed = deal.status == DealStatus.disputed;

    return SdCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.lg),
      // A disputed deal earns a red border. It's the one state where the card
      // should interrupt a scan rather than blend into the list.
      borderColor: disputed ? c.errorBorder : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: deal.category.tint(c).$1,
                  borderRadius: Radii.rMd,
                ),
                child: Icon(
                  deal.category.icon,
                  size: Sizes.iconLg,
                  color: deal.category.tint(c).$2,
                ),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SdType.titleMedium.copyWith(color: c.textPrimary),
                    ),
                    Gap.h2,
                    Row(
                      children: [
                        Text(
                          deal.reference,
                          style: SdType.bodySmall.copyWith(
                            color: c.textTertiary,
                            fontFeatures: const [],
                          ),
                        ),
                        Text(
                          '  •  ',
                          style: SdType.bodySmall.copyWith(
                            color: c.textTertiary,
                          ),
                        ),
                        Text(
                          deal.currentUserIsBuyer ? 'Buying' : 'Selling',
                          style: SdType.bodySmall.copyWith(
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (deal.status.holdsFunds)
                Padding(
                  padding: const EdgeInsets.only(left: Gap.sm),
                  child: SdLiveDot(color: deal.status.tone(c), size: 7),
                ),
            ],
          ),
          Gap.h16,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deal.currentUserIsBuyer ? 'You pay' : 'You receive',
                      style: SdType.bodySmall.copyWith(color: c.textTertiary),
                    ),
                    Gap.h2,
                    SdAmount(
                      deal.yourAmount,
                      size: SdAmountSize.medium,
                      color: c.textPrimary,
                    ),
                  ],
                ),
              ),
              SdStatusPill(deal.status),
            ],
          ),
          Gap.h12,
          Divider(color: c.border, height: 1),
          Gap.h12,
          Row(
            children: [
              SdAvatar(
                initials: other.initials,
                size: 24,
                level: other.verification,
              ),
              Gap.w8,
              Flexible(
                child: Text(
                  other.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SdType.bodySmall.copyWith(color: c.textSecondary),
                ),
              ),
              Gap.w8,
              SdTrustBadge(other.verification, compact: true),
              const Spacer(),
              Text(
                'Trust ${other.trustScore.value}',
                style: SdType.labelSmall.copyWith(
                  color: SdTrustRing.bandColor(other.trustScore.band, c),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
