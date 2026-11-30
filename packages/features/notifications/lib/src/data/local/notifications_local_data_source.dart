import 'package:database/database.dart';
import 'package:injectable/injectable.dart' hide Order;

/// Cache for the notifications feed. Wrapped in `Future` to keep the
/// repository contract async-friendly regardless of the backing store.
///
/// Identity is the string `uuid` (the server id); the integer store PK is
/// internal and only used for [removeNotification] / [removeActivity].
abstract interface class NotificationsLocalDataSource {
  /// Cached notifications, newest-first.
  Future<List<NotificationEntity>> notifications();

  /// Cached activity entries, newest-first.
  Future<List<ActivityEntity>> activities();

  /// Notifications whose local read-mark hasn't been pushed yet.
  Future<List<NotificationEntity>> pendingReads();

  Future<NotificationEntity?> getNotification(String uuid);

  Future<void> putNotification(NotificationEntity entity);

  Future<void> putActivity(ActivityEntity entity);

  /// Flags [uuid] as read locally and queues its read-mark for push. No-op if
  /// the row is unknown or already read.
  Future<void> markReadPending(String uuid);

  /// Hard-removes a notification by internal PK. Used by the pull reconciler.
  Future<void> removeNotification(int pk);

  /// Hard-removes an activity entry by internal PK. Used by the pull
  /// reconciler.
  Future<void> removeActivity(int pk);
}

@LazySingleton(as: NotificationsLocalDataSource)
class ObjectBoxNotificationsDataSource implements NotificationsLocalDataSource {
  ObjectBoxNotificationsDataSource(Store store)
    : _notifications = store.box<NotificationEntity>(),
      _activities = store.box<ActivityEntity>();

  final Box<NotificationEntity> _notifications;
  final Box<ActivityEntity> _activities;

  @override
  Future<List<NotificationEntity>> notifications() async {
    final query = _notifications
        .query()
        .order(NotificationEntity_.createdAt, flags: Order.descending)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<ActivityEntity>> activities() async {
    final query = _activities
        .query()
        .order(ActivityEntity_.createdAt, flags: Order.descending)
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<List<NotificationEntity>> pendingReads() async {
    final query = _notifications
        .query(NotificationEntity_.pendingRead.equals(true))
        .build();
    try {
      return await query.findAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<NotificationEntity?> getNotification(String uuid) async {
    final query = _notifications
        .query(NotificationEntity_.uuid.equals(uuid))
        .build();
    try {
      return await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  @override
  Future<void> putNotification(NotificationEntity entity) async {
    await _notifications.putAsync(entity);
  }

  @override
  Future<void> putActivity(ActivityEntity entity) async {
    await _activities.putAsync(entity);
  }

  @override
  Future<void> markReadPending(String uuid) async {
    final row = await getNotification(uuid);
    if (row == null || row.isRead) return;
    row
      ..isRead = true
      ..pendingRead = true;
    await _notifications.putAsync(row);
  }

  @override
  Future<void> removeNotification(int pk) async {
    await _notifications.removeAsync(pk);
  }

  @override
  Future<void> removeActivity(int pk) async {
    await _activities.removeAsync(pk);
  }
}
