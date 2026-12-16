import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/formatters.dart';
import '../domain/models/deal_event.dart';
import 'sd_amount.dart';

extension _EventVisuals on DealEventType {
  IconData get icon => switch (this) {
        DealEventType.created => Icons.edit_note_rounded,
        DealEventType.sent => Icons.send_rounded,
        DealEventType.accepted => Icons.handshake_rounded,
        DealEventType.declined => Icons.cancel_rounded,
        DealEventType.funded => Icons.lock_rounded,
        DealEventType.delivered => Icons.local_shipping_rounded,
        DealEventType.lateDeliveryReported => Icons.schedule_rounded,
        DealEventType.confirmed => Icons.task_alt_rounded,
        DealEventType.released => Icons.check_circle_rounded,
        DealEventType.disputeOpened => Icons.gavel_rounded,
        DealEventType.evidenceAdded => Icons.attach_file_rounded,
        DealEventType.disputeResolved => Icons.balance_rounded,
        DealEventType.refunded => Icons.undo_rounded,
        DealEventType.cancelled => Icons.remove_circle_outline_rounded,
        DealEventType.expired => Icons.timer_off_rounded,
        DealEventType.message => Icons.chat_bubble_outline_rounded,
      };

  Color tone(SdColors c) => switch (this) {
        DealEventType.funded => c.escrowHeld,
        DealEventType.released || DealEventType.confirmed => c.success,
        DealEventType.disputeOpened || DealEventType.declined => c.error,
        DealEventType.refunded => c.warning,
        _ => c.textSecondary,
      };
}

/// The deal's audit trail, oldest at the top.
///
/// Ledger events (money moved) are given a filled node and the amount; the
/// rest recede. A user scanning this should be able to find the moment their
/// money changed hands without reading a word.
class SdTimeline extends StatelessWidget {
  const SdTimeline({required this.events, super.key});

  final List<DealEvent> events;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    if (events.isEmpty) {
      return Text(
        'Nothing has happened yet.',
        style: SdType.bodySmall.copyWith(color: c.textTertiary),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < events.length; i++)
          _TimelineRow(
            event: events[i],
            isFirst: i == 0,
            isLast: i == events.length - 1,
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.event,
    required this.isFirst,
    required this.isLast,
  });

  final DealEvent event;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = event.type.tone(c);
    final isLedger = event.type.isLedgerEvent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rail: node plus the connector below it.
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 4,
                  color: isFirst ? Colors.transparent : c.border,
                ),
                Container(
                  width: isLedger ? 28 : 24,
                  height: isLedger ? 28 : 24,
                  decoration: BoxDecoration(
                    color: isLedger ? tone : c.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLedger ? tone : c.border,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    event.type.icon,
                    size: isLedger ? 14 : 12,
                    color: isLedger ? c.onPrimary : tone,
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: c.border)),
              ],
            ),
          ),
          Gap.w12,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: isLast ? 0 : Gap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.type.label,
                          style: SdType.titleSmall.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      if (event.amount != null)
                        SdAmount(
                          event.amount!,
                          size: SdAmountSize.small,
                          color: tone,
                        ),
                    ],
                  ),
                  Gap.h2,
                  Text(
                    '${event.isSystem ? 'SafeDeal' : event.actorName}'
                    '  •  ${Fmt.relative(event.at)}',
                    style: SdType.bodySmall.copyWith(color: c.textTertiary),
                  ),
                  if (event.detail != null) ...[
                    Gap.h4,
                    Text(
                      event.detail!,
                      style: SdType.bodySmall.copyWith(color: c.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
