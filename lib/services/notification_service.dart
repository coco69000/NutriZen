import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import '../l10n/app_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:flutter_timezone/flutter_timezone.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("FCM Message en arrière-plan: ${message.messageId}");
}

class NotificationService {
  final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  bool _initialized = false;
  DateTime? _lastCoachNotificationAt;
  int _coachNotificationsToday = 0;
  int _coachCountDay = -1;

  static const String channelHealthId = 'nutrizen_health_channel';
  static const String channelFastingId = 'nutrizen_fasting_channel';
  static const String channelFastingOngoingId =
      'nutrizen_fasting_ongoing_channel';
  static const String channelSocialId = 'nutrizen_social_channel';
  static const int ongoingFastingNotificationId = 998;
  static const int maxDailyCoachNotifications = 3;
  static const Duration minCoachNotificationGap = Duration(hours: 2);

  String _channelNameFor(String channelId, AppLocalizations l10n) {
    switch (channelId) {
      case channelFastingId:
        return l10n.notifChannelFastingName;
      case channelFastingOngoingId:
        return l10n.notifChannelFastingOngoingName;
      case channelSocialId:
        return l10n.notifChannelSocialName;
      default:
        return l10n.notifChannelHealthName;
    }
  }

  /// Empêche le spam nocturne (22h-08h) et limite les notifications coach/santé non urgentes.
  bool _canSendCoachNotification() {
    final now = DateTime.now();
    if (now.hour >= 22 || now.hour < 8) {
      return false;
    }
    if (_coachCountDay != now.day) {
      _coachCountDay = now.day;
      _coachNotificationsToday = 0;
    }
    if (_coachNotificationsToday >= maxDailyCoachNotifications) {
      return false;
    }
    if (_lastCoachNotificationAt != null &&
        now.difference(_lastCoachNotificationAt!) < minCoachNotificationGap) {
      return false;
    }
    return true;
  }

  AppLocalizations _l10n() {
    final deviceLocale = PlatformDispatcher.instance.locale;
    final matched = AppLocalizations.supportedLocales.firstWhere(
      (l) => l.languageCode == deviceLocale.languageCode,
      orElse: () => const Locale('en'),
    );
    return lookupAppLocalizations(matched);
  }

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    _initialized = true;

    tz_data.initializeTimeZones();
    try {
      final String timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    await _requestPermissions();
    await _createNotificationChannels();

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    _setupFCMListeners();
    await updateDeviceToken();
  }

  Future<void> _requestPermissions() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      final androidImpl = _localPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      // Ne pas forcer requestExactAlarmsPermission() au démarrage (Point 58)
    } else if (Platform.isIOS) {
      await _fcm.requestPermission(alert: true, badge: true, sound: true);
    }
  }

  Future<void> _createNotificationChannels() async {
    if (kIsWeb || !Platform.isAndroid) return;

    final androidImpl = _localPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidImpl != null) {
      final l10n = _l10n();
      await androidImpl.createNotificationChannel(
        AndroidNotificationChannel(
          channelHealthId,
          l10n.notifChannelHealthName,
          description: l10n.notifChannelHealthDesc,
          importance: Importance.high,
          enableVibration: true,
        ),
      );

      await androidImpl.createNotificationChannel(
        AndroidNotificationChannel(
          channelFastingId,
          l10n.notifChannelFastingName,
          description: l10n.notifChannelFastingDesc,
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
        ),
      );

      await androidImpl.createNotificationChannel(
        AndroidNotificationChannel(
          channelFastingOngoingId,
          l10n.notifChannelFastingOngoingName,
          description: l10n.notifChannelFastingOngoingDesc,
          importance: Importance.low,
          enableVibration: false,
          playSound: false,
        ),
      );

      await androidImpl.createNotificationChannel(
        AndroidNotificationChannel(
          channelSocialId,
          l10n.notifChannelSocialName,
          description: l10n.notifChannelSocialDesc,
          importance: Importance.high,
          enableVibration: true,
        ),
      );
    }
  }

  Future<void> updateDeviceToken([String? forcedToken]) async {
    if (kIsWeb) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final token = forcedToken ?? await _fcm.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'fcmToken': token,
          'tokenUpdatedAt': FieldValue.serverTimestamp(),
          'platform': Platform.operatingSystem,
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("Erreur mise à jour Token FCM: $e");
    }
  }

  Future<void> deleteDeviceToken() async {
    if (kIsWeb) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'fcmToken': FieldValue.delete()});
      }
      await _fcm.deleteToken();
    } catch (e) {
      debugPrint("Erreur suppression Token FCM: $e");
    }
  }

  void _setupFCMListeners() {
    _fcm.onTokenRefresh.listen((newToken) {
      updateDeviceToken(newToken);
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        showInstantNotification(
          id: 10000 + (message.hashCode.abs() % 80000),
          title: notification.title ?? 'NutriZen',
          body: notification.body ?? '',
          channelId: channelSocialId,
        );
      }
    });
  }

  void _onNotificationTapped(NotificationResponse response) {
    debugPrint("Notification cliquée avec payload: ${response.payload}");
  }

  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String channelId = channelHealthId,
    String? payload,
    bool bypassQuietHours = false,
  }) async {
    if (kIsWeb) return;
    if (channelId == channelHealthId && !bypassQuietHours) {
      if (!_canSendCoachNotification()) {
        debugPrint('Notification santé ignorée (heures calmes ou quota atteint).');
        return;
      }
      _lastCoachNotificationAt = DateTime.now();
      _coachNotificationsToday++;
    }
    final l10n = _l10n();
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      channelId,
      _channelNameFor(channelId, l10n),
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(body),
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: platformDetails,
      payload: payload,
    );
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String channelId = channelFastingId,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (scheduledDate.isBefore(DateTime.now())) return;

    final l10n = _l10n();
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        _channelNameFor(channelId, l10n),
        importance: Importance.max,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
      ),
      iOS: const DarwinNotificationDetails(),
    );

    try {
      await _localPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
    } catch (e) {
      debugPrint("Alarme exacte refusée ($e), repli sur alarme inexacte.");
      try {
        await _localPlugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      } catch (e2) {
        debugPrint("Erreur programmation notification: $e2");
      }
    }
  }

  Future<void> cancelNotification(int id) async {
    if (kIsWeb) return;
    await _localPlugin.cancel(id: id);
  }

  /// Notification silencieuse persistante (Android) affichant le compte à rebours du jeûne en temps réel.
  Future<void> showOngoingFastingNotification({
    required DateTime startTime,
    required Duration targetDuration,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;

    final DateTime targetEndTime = startTime.add(targetDuration);
    final Duration elapsed = DateTime.now().difference(startTime);
    final bool isGoalReached = DateTime.now().isAfter(targetEndTime);
    final int progressPercent = targetDuration.inSeconds > 0
        ? ((elapsed.inSeconds / targetDuration.inSeconds) * 100)
            .clamp(0, 100)
            .round()
        : 0;

    final l10n = _l10n();
    final String endHour = targetEndTime.hour.toString().padLeft(2, '0');
    final String endMin = targetEndTime.minute.toString().padLeft(2, '0');
    final String formattedEnd = '$endHour:$endMin';
    final String bodyText = isGoalReached
        ? l10n.notifFastingGoalReachedBody(formattedEnd)
        : l10n.notifFastingOngoingBody(formattedEnd, '$progressPercent');

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      channelFastingOngoingId,
      l10n.notifChannelFastingOngoingName,
      channelDescription: l10n.notifChannelFastingOngoingDesc,
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      silent: true,
      playSound: false,
      enableVibration: false,
      onlyAlertOnce: true,
      usesChronometer: true,
      chronometerCountDown: !isGoalReached,
      when: isGoalReached
          ? startTime.millisecondsSinceEpoch
          : targetEndTime.millisecondsSinceEpoch,
      showWhen: true,
      showProgress: true,
      maxProgress: 100,
      progress: progressPercent,
    );

    final NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
    );

    await _localPlugin.show(
      id: ongoingFastingNotificationId,
      title: isGoalReached
          ? l10n.notifFastingGoalReachedTitle
          : l10n.notifFastingOngoingTitle,
      body: bodyText,
      notificationDetails: platformDetails,
      payload: 'fasting_ongoing',
    );
  }

  Future<void> cancelOngoingFastingNotification() async {
    if (kIsWeb) return;
    await _localPlugin.cancel(id: ongoingFastingNotificationId);
  }
}
