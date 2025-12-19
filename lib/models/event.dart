import 'package:intl/intl.dart';

class Event {
  String id;
  String title;
  DateTime startTime;
  DateTime endTime;
  String description;
  bool isAllDay;
  int reminderMinutes;

  Event({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    this.description = '',
    this.isAllDay = false,
    this.reminderMinutes = 0,
  });

  // 转换为Map，用于数据库存储
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime.toIso8601String(),
      'description': description,
      'is_all_day': isAllDay ? 1 : 0,
      'reminder_minutes': reminderMinutes,
    };
  }

  // 从Map创建Event对象
  factory Event.fromMap(Map<String, dynamic> map) {
    return Event(
      id: map['id'],
      title: map['title'],
      startTime: DateTime.parse(map['start_time']),
      endTime: DateTime.parse(map['end_time']),
      description: map['description'],
      isAllDay: map['is_all_day'] == 1,
      reminderMinutes: map['reminder_minutes'] ?? 0,
    );
  }

  // 创建新事件的工厂方法（自动生成ID）
  factory Event.create({
    required String title,
    required DateTime startTime,
    required DateTime endTime,
    String description = '',
    bool isAllDay = false,
    int reminderMinutes = 0,
  }) {
    return Event(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      startTime: startTime,
      endTime: endTime,
      description: description,
      isAllDay: isAllDay,
      reminderMinutes: reminderMinutes,
    );
  }

  // 格式化显示时间
  String get formattedTime {
    if (isAllDay) return '全天';
    final dateFormat = DateFormat('MM-dd HH:mm');
    return '${dateFormat.format(startTime)} - ${dateFormat.format(endTime)}';
  }

  // 获取日期部分（忽略时间）
  DateTime get dateOnly {
    return DateTime(startTime.year, startTime.month, startTime.day);
  }

  @override
  String toString() {
    return 'Event(id: $id, title: $title, time: $formattedTime)';
  }
}