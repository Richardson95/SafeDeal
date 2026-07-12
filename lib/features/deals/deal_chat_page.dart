import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';


/// The message thread attached to a deal.
///
/// Framed as evidence, not chat. The banner at the top says so plainly: every
/// message is timestamped, kept with the deal, and readable by a dispute agent.
/// People behave differently when they know the record is admissible.
class DealChatPage extends ConsumerStatefulWidget {
  const DealChatPage({required this.dealId, super.key});

  final String dealId;

  @override
  ConsumerState<DealChatPage> createState() => _DealChatPageState();
}

class _DealChatPageState extends ConsumerState<DealChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final can = _controller.text.trim().isNotEmpty;
      if (can != _canSend) setState(() => _canSend = can);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();

    await ref.read(escrowRepositoryProvider).sendMessage(widget.dealId, text);
    if (!mounted) return;

    // Jump to the newest message after the frame that inserts it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: Motion.normal,
        curve: Motion.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dealAsync = ref.watch(dealProvider(widget.dealId));
    final messagesAsync = ref.watch(dealMessagesProvider(widget.dealId));

    return SecureScreen(
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          leading: const BackButton(),
          titleSpacing: 0,
          title: dealAsync.maybeWhen(
            data: (deal) => Row(
              children: [
                SdAvatar(
                  initials: deal.counterparty.initials,
                  size: 34,
                  level: deal.counterparty.verification,
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        deal.counterparty.displayName,
                        style: SdType.titleSmall.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        deal.reference,
                        style: SdType.bodySmall.copyWith(
                          fontSize: 11,
                          color: c.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: c.warningSubtle,
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.lg,
                vertical: Gap.sm,
              ),
              child: Row(
                children: [
                  Icon(Icons.gavel_rounded, size: 14, color: c.onWarningSubtle),
                  Gap.w8,
                  Expanded(
                    child: Text(
                      'Kept with the deal. A dispute agent can read this.',
                      style: SdType.bodySmall.copyWith(
                        fontSize: 11.5,
                        color: c.onWarningSubtle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: messagesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Text(
                    'Could not load messages.',
                    style: SdType.bodyMedium.copyWith(color: c.textTertiary),
                  ),
                ),
                data: (messages) {
                  if (messages.isEmpty) {
                    return const SdEmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No messages yet',
                      message:
                          'Agree the details here so there is a record of what '
                          'was promised.',
                    );
                  }
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      Gap.lg,
                      Gap.lg,
                      Gap.lg,
                      Gap.md,
                    ),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final message = messages[i];
                      final showDay = i == 0 ||
                          !Fmt.sameDay(messages[i - 1].sentAt, message.sentAt);

                      return Column(
                        children: [
                          if (showDay) SdChatDayDivider(at: message.sentAt),
                          SdChatBubble(message: message),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _Composer(
              controller: _controller,
              canSend: _canSend,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.canSend,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool canSend;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Attach evidence',
                onPressed: () => SdSnack.info(
                  context,
                  'File attachments arrive with the evidence uploader.',
                ),
                icon: Icon(Icons.attach_file_rounded, color: c.textSecondary),
              ),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    style: SdType.bodyMedium.copyWith(color: c.textPrimary),
                    cursorColor: c.primaryEmphasis,
                    decoration: InputDecoration(
                      hintText: 'Write a message…',
                      hintStyle: SdType.bodyMedium.copyWith(
                        color: c.textTertiary,
                      ),
                      filled: true,
                      fillColor: c.surfaceSunken,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: Gap.lg,
                        vertical: Gap.md,
                      ),
                      border: const OutlineInputBorder(
                        borderRadius: Radii.rXl,
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: const OutlineInputBorder(
                        borderRadius: Radii.rXl,
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: Radii.rXl,
                        borderSide: BorderSide(color: c.focusRing, width: 1.4),
                      ),
                    ),
                  ),
                ),
              ),
              Gap.w8,
              AnimatedScale(
                scale: canSend ? 1 : 0.85,
                duration: Motion.fast,
                child: Material(
                  color: canSend ? c.primary : c.surfaceSunken,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: canSend ? onSend : null,
                    child: Padding(
                      padding: const EdgeInsets.all(Gap.md),
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        size: 20,
                        color: canSend ? c.onPrimary : c.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
