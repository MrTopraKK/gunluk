import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'agenda_store.dart';

enum ReminderStatus { ready, permissionRequired, limited, failed }

class ReminderService {
  static const _payloadPrefix = 'gunluk-agenda:';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'agenda_reminders',
      'Ajanda hatırlatıcıları',
      channelDescription: 'Saat verdiğin ajanda kayıtları',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(threadIdentifier: 'agenda_reminders'),
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<ReminderStatus> _lastSync = Future.value(ReminderStatus.ready);

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<bool> openSettings() async {
    try {
      if (_android case final android?) {
        return await android.openAppNotificationSettings() ?? false;
      }
      return await _ios?.openAppNotificationSettings() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<ReminderStatus> sync(
    List<AgendaItem> items, {
    bool requestPermission = false,
  }) {
    // Saved snapshots must reach the scheduler in order, even on app resume.
    return _lastSync = _lastSync.then((_) async {
      try {
        return await _reconcile(items, requestPermission: requestPermission);
      } catch (error) {
        debugPrint(
          'Ajanda bildirimleri güncellenemedi (${error.runtimeType}).',
        );
        return ReminderStatus.failed;
      }
    });
  }

  Future<ReminderStatus> _reconcile(
    List<AgendaItem> items, {
    required bool requestPermission,
  }) async {
    if (_android == null && _ios == null) return ReminderStatus.ready;
    if (!_initialized) {
      final initialized = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_reminder'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      if (initialized != true) return ReminderStatus.failed;
      tz_data.initializeTimeZones();
      _initialized = true;
    }

    final pending = <int, PendingNotificationRequest>{
      for (final request in await _plugin.pendingNotificationRequests())
        if (request.payload?.startsWith(_payloadPrefix) ?? false)
          request.id: request,
    };
    final timedItems = items.where((item) => item.reminderAt != null);
    if (timedItems.isEmpty) {
      for (final id in pending.keys) {
        await _plugin.cancel(id: id);
      }
      return ReminderStatus.ready;
    }

    final deviceZone = await FlutterTimezone.getLocalTimezone();
    final location = tz.getLocation(deviceZone.identifier);
    final now = DateTime.now();
    final candidates = {
      for (final item in timedItems)
        item.id!: _Reminder(
          item.title,
          tz.TZDateTime.from(item.reminderAt!, location),
        ),
    };
    final upcoming =
        candidates.entries
            .where((entry) => entry.value.time.isAfter(now))
            .toList()
          ..sort((a, b) => a.value.time.compareTo(b.value.time));
    final limit = _ios == null ? upcoming.length : 64;
    final planned = Map.fromEntries(upcoming.take(limit));

    for (final request in pending.values.toList()) {
      final candidate = candidates[request.id];
      // A valid Android alarm may still be pending after its requested time.
      final stillDue =
          candidate != null &&
          (planned.containsKey(request.id) || !candidate.time.isAfter(now));
      if (!stillDue || !candidate.matches(request)) {
        await _plugin.cancel(id: request.id);
        pending.remove(request.id);
      }
    }
    if (planned.isEmpty) return ReminderStatus.ready;

    if (!await _hasPermission(requestPermission)) {
      return ReminderStatus.permissionRequired;
    }
    for (final entry in planned.entries) {
      final reminder = entry.value;
      if (pending.containsKey(entry.key) ||
          !reminder.time.isAfter(DateTime.now())) {
        continue;
      }
      await _plugin.zonedSchedule(
        id: entry.key,
        title: reminder.title,
        body: 'Ajanda hatırlatıcısı',
        scheduledDate: reminder.time,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: reminder.payload,
      );
    }
    return upcoming.length > limit
        ? ReminderStatus.limited
        : ReminderStatus.ready;
  }

  Future<bool> _hasPermission(bool request) async {
    if (_android case final android?) {
      if (await android.areNotificationsEnabled() == true) return true;
      return request && await android.requestNotificationsPermission() == true;
    }
    final ios = _ios!;
    if ((await ios.checkPermissions())?.isEnabled == true) return true;
    return request &&
        await ios.requestPermissions(alert: true, sound: true) == true;
  }
}

class _Reminder {
  const _Reminder(this.title, this.time);

  final String title;
  final tz.TZDateTime time;

  String get payload =>
      '${ReminderService._payloadPrefix}${time.location.name}:${time.millisecondsSinceEpoch}';

  bool matches(PendingNotificationRequest request) =>
      request.payload == payload && request.title == title;
}
