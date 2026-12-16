import 'dart:async';

import '../../domain/models/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository() {
    _items = _seed();
  }

  final _ctl = StreamController<List<AppNotification>>.broadcast();
  late List<AppNotification> _items;

  void _publish() {
    if (!_ctl.isClosed) _ctl.add(List.unmodifiable(_items));
  }

  @override
  Stream<List<AppNotification>> watchNotifications() async* {
    yield List.unmodifiable(_items);
    yield* _ctl.stream;
  }

  @override
  Stream<int> unreadCount() =>
      watchNotifications().map((all) => all.where((n) => !n.read).length);

  @override
  Future<void> markRead(String id) async {
    _items = [
      for (final n in _items) if (n.id == id) n.copyWith(read: true) else n,
    ];
    _publish();
  }

  @override
  Future<void> markAllRead() async {
    _items = [for (final n in _items) n.copyWith(read: true)];
    _publish();
  }

  void dispose() => _ctl.close();

  static List<AppNotification> _seed() {
    final now = DateTime.now();
    return [
      AppNotification(
        id: 'n1',
        kind: NotificationKind.dispute,
        title: 'Evidence needed',
        body:
            'Kola Adeyemi responded to your dispute on SD-2WD6HK. Add anything '
            'else that supports your case before the window closes.',
        createdAt: now.subtract(const Duration(hours: 2)),
        dealId: 'deal_4',
        dealReference: 'SD-2WD6HK',
      ),
      AppNotification(
        id: 'n2',
        kind: NotificationKind.money,
        title: 'Awaiting your payment',
        body:
            'Lagos Auto Hub Ltd accepted your terms on SD-9LM4TR. Deposit '
            '₦1,902,500 to start the deal safely.',
        createdAt: now.subtract(const Duration(hours: 5)),
        dealId: 'deal_3',
        dealReference: 'SD-9LM4TR',
      ),
      AppNotification(
        id: 'n3',
        kind: NotificationKind.deal,
        title: 'Bella Nwosu is waiting',
        body:
            'You marked SD-3XQ8VD as delivered. The buyer has 3 days to '
            'confirm before the payment releases automatically.',
        createdAt: now.subtract(const Duration(days: 1)),
        dealId: 'deal_2',
        dealReference: 'SD-3XQ8VD',
      ),
      AppNotification(
        id: 'n4',
        kind: NotificationKind.security,
        title: 'New sign-in',
        body:
            'Your account was accessed from a Pixel 8 in Lagos. If this was '
            'not you, change your password immediately.',
        createdAt: now.subtract(const Duration(days: 2)),
        read: true,
      ),
      AppNotification(
        id: 'n5',
        kind: NotificationKind.money,
        title: 'Payment received',
        body: '₦318,250 from SD-6RB3YF was paid to your bank account.',
        createdAt: now.subtract(const Duration(days: 33)),
        read: true,
        dealId: 'deal_5',
        dealReference: 'SD-6RB3YF',
      ),
    ];
  }
}
