import '../models/app_notification.dart';

/// The notification centre.
abstract interface class NotificationRepository {
  /// Newest first.
  Stream<List<AppNotification>> watchNotifications();

  /// Drives the badge on the bell.
  Stream<int> unreadCount();

  Future<void> markRead(String id);

  Future<void> markAllRead();
}
