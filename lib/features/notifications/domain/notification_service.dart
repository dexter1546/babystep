import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;

// ── Settings keys ────────────────────────────────────────────────────────────

class NotifSettings {
  final bool feedingReminder;
  final bool sleepReminder;
  final bool diaperReminder;
  final bool morningBriefing;
  final int feedingIntervalMin; // default 180
  final int diaperIntervalMin; // default 180
  final int morningHour; // default 7

  const NotifSettings({
    this.feedingReminder = true,
    this.sleepReminder = true,
    this.diaperReminder = true,
    this.morningBriefing = true,
    this.feedingIntervalMin = 180,
    this.diaperIntervalMin = 180,
    this.morningHour = 7,
  });

  NotifSettings copyWith({
    bool? feedingReminder,
    bool? sleepReminder,
    bool? diaperReminder,
    bool? morningBriefing,
    int? feedingIntervalMin,
    int? diaperIntervalMin,
    int? morningHour,
  }) =>
      NotifSettings(
        feedingReminder: feedingReminder ?? this.feedingReminder,
        sleepReminder: sleepReminder ?? this.sleepReminder,
        diaperReminder: diaperReminder ?? this.diaperReminder,
        morningBriefing: morningBriefing ?? this.morningBriefing,
        feedingIntervalMin: feedingIntervalMin ?? this.feedingIntervalMin,
        diaperIntervalMin: diaperIntervalMin ?? this.diaperIntervalMin,
        morningHour: morningHour ?? this.morningHour,
      );
}

// ── Provider ─────────────────────────────────────────────────────────────────

final notifSettingsProvider =
    StateNotifierProvider<NotifSettingsNotifier, NotifSettings>((ref) {
  return NotifSettingsNotifier();
});

class NotifSettingsNotifier extends StateNotifier<NotifSettings> {
  NotifSettingsNotifier() : super(const NotifSettings()) {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    state = NotifSettings(
      feedingReminder: p.getBool('notif_feeding') ?? true,
      sleepReminder: p.getBool('notif_sleep') ?? true,
      diaperReminder: p.getBool('notif_diaper') ?? true,
      morningBriefing: p.getBool('notif_morning') ?? true,
      feedingIntervalMin: p.getInt('notif_feeding_interval') ?? 180,
      diaperIntervalMin: p.getInt('notif_diaper_interval') ?? 180,
      morningHour: p.getInt('notif_morning_hour') ?? 7,
    );
  }

  Future<void> update(NotifSettings s) async {
    state = s;
    final p = await SharedPreferences.getInstance();
    await p.setBool('notif_feeding', s.feedingReminder);
    await p.setBool('notif_sleep', s.sleepReminder);
    await p.setBool('notif_diaper', s.diaperReminder);
    await p.setBool('notif_morning', s.morningBriefing);
    await p.setInt('notif_feeding_interval', s.feedingIntervalMin);
    await p.setInt('notif_diaper_interval', s.diaperIntervalMin);
    await p.setInt('notif_morning_hour', s.morningHour);
  }
}

// ── Notification service ─────────────────────────────────────────────────────

final notifServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  // ── Schedule feeding reminder ──────────────────────────────────────────

  Future<void> scheduleFeedingReminder({required int minutesFromNow}) async {
    await init();
    await _plugin.zonedSchedule(
      1,
      'Feeding reminder 🍼',
      'It might be time for the next feeding.',
      tz.TZDateTime.now(tz.local).add(Duration(minutes: minutesFromNow)),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'feeding', 'Feeding reminders',
          channelDescription: 'Reminds you when it\'s time to feed',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  // ── Schedule diaper reminder ───────────────────────────────────────────

  Future<void> scheduleDiaperReminder({required int minutesFromNow}) async {
    await init();
    await _plugin.zonedSchedule(
      2,
      'Diaper check 🧷',
      'Time to check the diaper!',
      tz.TZDateTime.now(tz.local).add(Duration(minutes: minutesFromNow)),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'diaper', 'Diaper reminders',
          channelDescription: 'Reminds you to check the diaper',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  // ── Schedule morning briefing ──────────────────────────────────────────

  Future<void> scheduleMorningBriefing({required int hour}) async {
    await init();
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      3,
      'Good morning! ☀️',
      'Check your baby\'s daily summary.',
      scheduled,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'morning', 'Morning briefing',
          channelDescription: 'Daily morning summary',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ── Cancel ─────────────────────────────────────────────────────────────

  Future<void> cancelFeeding() => _plugin.cancel(1);
  Future<void> cancelDiaper() => _plugin.cancel(2);
  Future<void> cancelMorning() => _plugin.cancel(3);
  Future<void> cancelAll() => _plugin.cancelAll();

  // ── Show instant notification ──────────────────────────────────────────

  Future<void> showNow({required String title, required String body}) async {
    await init();
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'general', 'General',
          channelDescription: 'General notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}
