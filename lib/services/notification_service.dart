import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import '../models/event.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  late FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _isInitialized = false;

  // 初始化通知服务
  Future<void> initialize() async {
    if (_isInitialized) return;

    // 初始化时区
    tz.initializeTimeZones();
    
    _notificationsPlugin = FlutterLocalNotificationsPlugin();

    // Android 配置
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS 配置 - 简化版本，兼容新版
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    final InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    _isInitialized = true;
    print('✅ 通知服务初始化成功');
  }

  // 请求通知权限
  Future<bool> requestPermissions() async {
    try {
      // 新版本的权限请求方式
      final bool? result = await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );

      return result ?? false;
    } catch (e) {
      print('请求通知权限失败: $e');
      // 如果请求失败，仍然尝试继续
      return true;
    }
  }

  // 调度事件提醒
  Future<void> scheduleEventReminder(Event event, int minutesBefore) async {
    if (!_isInitialized) await initialize();
    if (minutesBefore <= 0) return;

    // 计算提醒时间（事件开始前X分钟）
    final reminderTime = event.startTime.subtract(Duration(minutes: minutesBefore));
    
    // 如果提醒时间已过，不调度
    if (reminderTime.isBefore(DateTime.now())) {
      print('⚠️ 提醒时间已过，不调度通知');
      return;
    }

    // 转换为时区时间
    final location = tz.getLocation('Asia/Shanghai');
    final scheduledDate = tz.TZDateTime.from(reminderTime, location);

    // 通知详情
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'event_reminder_channel',
      '日程提醒',
      channelDescription: '日程开始前提醒',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _notificationsPlugin.zonedSchedule(
        event.hashCode, // 使用事件hashCode作为通知ID
        '日程提醒: ${event.title}',
        '开始时间: ${event.formattedTime}',
        scheduledDate,
        details,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      
      print('✅ 已调度提醒: ${event.title} (提前 $minutesBefore 分钟)');
    } catch (e) {
      print('调度通知失败: $e');
    }
  }

  // 取消事件提醒
  Future<void> cancelEventReminder(Event event) async {
    if (!_isInitialized) return;
    
    try {
      await _notificationsPlugin.cancel(event.hashCode);
      print('✅ 已取消提醒: ${event.title}');
    } catch (e) {
      print('取消通知失败: $e');
    }
  }

  // 取消所有提醒
  Future<void> cancelAllReminders() async {
    if (!_isInitialized) return;
    
    try {
      await _notificationsPlugin.cancelAll();
      print('✅ 已取消所有提醒');
    } catch (e) {
      print('取消所有通知失败: $e');
    }
  }

  // 通知点击处理
  void _onNotificationTap(NotificationResponse response) {
    print('通知被点击: ${response.id}');
    // 这里可以添加跳转到事件详情的逻辑
  }

  // 立即显示测试通知（用于调试）
  Future<void> showTestNotification() async {
    if (!_isInitialized) await initialize();

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'test_channel',
      '测试通知',
      channelDescription: '用于测试通知功能',
      importance: Importance.max,
      priority: Priority.high,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      999,
      '测试通知',
      '通知功能工作正常！',
      details,
    );
  }
}