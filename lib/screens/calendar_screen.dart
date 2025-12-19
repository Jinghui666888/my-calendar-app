import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models/event.dart';
import '../database/database_helper.dart';
import '../services/notification_service.dart';
import 'event_form_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime(2025, 12, 17);
  DateTime? _selectedDay = DateTime(2025, 12, 17);
  List<Event> _selectedEvents = [];
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final NotificationService _notificationService = NotificationService();
  final Map<DateTime, List<Event>> _events = {};

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      // 从数据库加载所有事件
      final allEvents = await _dbHelper.getAllEvents();

      // 按日期分组
      final Map<DateTime, List<Event>> groupedEvents = {};
      for (final event in allEvents) {
        final date = DateTime(
            event.startTime.year, event.startTime.month, event.startTime.day);
        if (!groupedEvents.containsKey(date)) {
          groupedEvents[date] = [];
        }
        groupedEvents[date]!.add(event);
      }

      if (mounted) {
        setState(() {
          _events.clear();
          _events.addAll(groupedEvents);
          _selectedEvents = _getEventsForDay(_selectedDay!);
        });
      }
    } catch (e) {
      print('加载事件失败: $e');
    }
  }

  // 添加这个辅助方法
  List<Event> _getEventsForDay(DateTime day) {
    final normalizedDay = DateTime(day.year, day.month, day.day);
    return _events[normalizedDay] ?? [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的日历'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              _showAddEventDialog();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 日历部分
          TableCalendar<Event>(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            selectedDayPredicate: (day) {
              return isSameDay(_selectedDay, day);
            },
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
                _selectedEvents = _getEventsForDay(selectedDay);
              });
            },
            onFormatChanged: (format) {
              setState(() {
                _calendarFormat = format;
              });
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
            eventLoader: (day) {
              return _getEventsForDay(day);
            },
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                if (events.isNotEmpty) {
                  return Positioned(
                    right: 1,
                    bottom: 1,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${events.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '今日日程',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 事件列表
          Expanded(
            child: _selectedEvents.isEmpty
                ? const Center(
                    child: Text(
                      '今天没有日程安排',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _selectedEvents.length,
                    itemBuilder: (context, index) {
                      final event = _selectedEvents[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.blue[100],
                            child: const Icon(
                              Icons.event,
                              color: Colors.blue,
                            ),
                          ),
                          title: Text(event.title),
                          subtitle: Text(event.formattedTime),
                          trailing: IconButton(
                            icon: const Icon(Icons.more_vert),
                            onPressed: () {
                              _showEventActions(event);
                            },
                          ),
                          onTap: () {
                            _showEventDetails(event);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showAddEventDialog() async {
    final Event? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EventFormScreen(
          selectedDate: _selectedDay,
        ),
      ),
    );

    if (result != null && mounted) {
      try {
        // 保存到数据库
        await _dbHelper.insertEvent(result);

        // 如果设置了提醒，调度通知
        if (result.reminderMinutes > 0) {
          await _notificationService.scheduleEventReminder(
            result,
            result.reminderMinutes,
          );
        }

        // 更新本地状态
        setState(() {
          final eventDay = DateTime(
              result.startTime.year, result.startTime.month, result.startTime.day);
          if (!_events.containsKey(eventDay)) {
            _events[eventDay] = [];
          }
          _events[eventDay]!.add(result);

          if (isSameDay(eventDay, _selectedDay)) {
            _selectedEvents = _getEventsForDay(_selectedDay!);
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('日程添加成功'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        print('保存事件失败: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('保存失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showEventDetails(Event event) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(event.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('时间: ${event.formattedTime}'),
              const SizedBox(height: 10),
              Text('备注: ${event.description.isNotEmpty ? event.description : "无"}'),
              if (event.reminderMinutes > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Text('提醒: 提前 ${event.reminderMinutes} 分钟'),
                  ],
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }

  void _showEventActions(Event event) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                _showEditEventDialog(event);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirm(event);
              },
            ),
          ],
        );
      },
    );
  }

  void _showEditEventDialog(Event event) async {
    final Event? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EventFormScreen(
          existingEvent: event,
        ),
      ),
    );

    if (result != null && mounted) {
      try {
        // 更新数据库
        await _dbHelper.updateEvent(result);

        // 更新提醒
        if (result.reminderMinutes > 0) {
          await _notificationService.scheduleEventReminder(
            result,
            result.reminderMinutes,
          );
        }

        // 更新本地状态
        setState(() {
          final oldDay = DateTime(
              event.startTime.year, event.startTime.month, event.startTime.day);
          final newDay = DateTime(result.startTime.year,
              result.startTime.month, result.startTime.day);

          // 从原日期移除
          if (_events.containsKey(oldDay)) {
            _events[oldDay]!.removeWhere((e) => e.id == event.id);
            if (_events[oldDay]!.isEmpty) {
              _events.remove(oldDay);
            }
          }

          // 添加到新日期
          if (!_events.containsKey(newDay)) {
            _events[newDay] = [];
          }
          _events[newDay]!.add(result);

          // 更新当前显示
          _selectedEvents = _getEventsForDay(_selectedDay!);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('日程修改成功'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        print('更新事件失败: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('更新失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showDeleteConfirm(Event event) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('确认删除'),
          content: Text('确定要删除 "${event.title}" 吗？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () async {
                try {
                  // 从数据库删除
                  await _dbHelper.deleteEvent(event.id);

                  // 取消提醒
                  await _notificationService.cancelEventReminder(event);

                  // 更新本地状态
                  if (mounted) {
                    setState(() {
                      _selectedEvents.removeWhere((e) => e.id == event.id);

                      final eventDay = DateTime(event.startTime.year,
                          event.startTime.month, event.startTime.day);
                      if (_events.containsKey(eventDay)) {
                        _events[eventDay]!
                            .removeWhere((e) => e.id == event.id);
                        if (_events[eventDay]!.isEmpty) {
                          _events.remove(eventDay);
                        }
                      }
                    });
                  }

                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('日程已删除'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  print('删除事件失败: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('删除失败: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: const Text('删除', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }
}
// import 'package:flutter/material.dart';
// import 'package:table_calendar/table_calendar.dart';
// import '../models/event.dart';

// class CalendarScreen extends StatefulWidget {
//   const CalendarScreen({super.key});

//   @override
//   State<CalendarScreen> createState() => _CalendarScreenState();
// }
// void initState() {
//   super.initState();
//   _selectedEvents = _getEventsForDay(_selectedDay!);
// }

// class _CalendarScreenState extends State<CalendarScreen> {
//   CalendarFormat _calendarFormat = CalendarFormat.month;
//   DateTime _focusedDay = DateTime.now();
//   DateTime? _selectedDay;
//   List<Event> _selectedEvents = [];

//  // 临时测试数据
// final Map<DateTime, List<Event>> _events = {
//   // 今天 - 2025年12月17日（根据你的截图）
//   DateTime(2025, 12, 17): [
//     Event(
//       id: '1',
//       title: 'Flutter开发',
//       startTime: DateTime(2025, 12, 17, 10, 0),  // 今天10:00
//       endTime: DateTime(2025, 12, 17, 12, 0),   // 今天12:00
//       description: '开发日历应用',
//     ),
//     Event(
//       id: '2',
//       title: '团队会议',
//       startTime: DateTime(2025, 12, 17, 14, 30), // 今天14:30
//       endTime: DateTime(2025, 12, 17, 15, 30),  // 今天15:30
//       description: '项目进度讨论',
//     ),
//   ],
//   // 明天 - 2025年12月18日
//   DateTime(2025, 12, 18): [
//     Event(
//       id: '3',
//       title: '医生预约',
//       startTime: DateTime(2025, 12, 18, 9, 0),
//       endTime: DateTime(2025, 12, 18, 10, 0),
//     ),
//     Event(
//       id: '4',
//       title: '午餐约会',
//       startTime: DateTime(2025, 12, 18, 12, 30),
//       endTime: DateTime(2025, 12, 18, 13, 30),
//     ),
//   ],
//   // 后天 - 2025年12月19日
//   DateTime(2025, 12, 19): [
//     Event(
//       id: '5',
//       title: '全天会议',
//       startTime: DateTime(2025, 12, 19, 9, 0),
//       endTime: DateTime(2025, 12, 19, 17, 0),
//       isAllDay: true,
//     ),
//   ],
// };

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('我的日历'),
//         actions: [
//           IconButton(
//             icon: const Icon(Icons.add),
//             onPressed: () {
//               _showAddEventDialog();
//             },
//           ),
//         ],
//       ),
//       body: Column(
//         children: [
//           // 日历部分
//           TableCalendar<Event>(
//             firstDay: DateTime.utc(2020, 1, 1),
//             lastDay: DateTime.utc(2030, 12, 31),
//             focusedDay: _focusedDay,
//             calendarFormat: _calendarFormat,
//             selectedDayPredicate: (day) {
//               return isSameDay(_selectedDay, day);
//             },
//             onDaySelected: (selectedDay, focusedDay) {
//   setState(() {
//     _selectedDay = selectedDay;
//     _focusedDay = focusedDay;
//     _selectedEvents = _getEventsForDay(selectedDay); // 使用新方法
//   });
// },
//             onFormatChanged: (format) {
//               setState(() {
//                 _calendarFormat = format;
//               });
//             },
//             onPageChanged: (focusedDay) {
//               _focusedDay = focusedDay;
//             },
//             eventLoader: (day) {
//   return _getEventsForDay(day); // 使用新方法
// },
//             calendarBuilders: CalendarBuilders(
//               markerBuilder: (context, day, events) {
//                 if (events.isNotEmpty) {
//                   return Positioned(
//                     right: 1,
//                     bottom: 1,
//                     child: Container(
//                       padding: const EdgeInsets.all(2),
//                       decoration: BoxDecoration(
//                         color: Colors.red,
//                         borderRadius: BorderRadius.circular(6),
//                       ),
//                       child: Text(
//                         '${events.length}',
//                         style: const TextStyle(
//                           color: Colors.white,
//                           fontSize: 10,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                     ),
//                   );
//                 }
//                 return null;
//               },
//             ),
//           ),
//           const SizedBox(height: 16),
//           const Padding(
//             padding: EdgeInsets.symmetric(horizontal: 16),
//             child: Align(
//               alignment: Alignment.centerLeft,
//               child: Text(
//                 '今日日程',
//                 style: TextStyle(
//                   fontSize: 18,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//             ),
//           ),
//           const SizedBox(height: 8),
//           // 事件列表
//           Expanded(
//             child: _selectedEvents.isEmpty
//                 ? const Center(
//                     child: Text(
//                       '今天没有日程安排',
//                       style: TextStyle(color: Colors.grey),
//                     ),
//                   )
//                 : ListView.builder(
//                     itemCount: _selectedEvents.length,
//                     itemBuilder: (context, index) {
//                       final event = _selectedEvents[index];
//                       return Card(
//                         margin: const EdgeInsets.symmetric(
//                           horizontal: 16,
//                           vertical: 4,
//                         ),
//                         child: ListTile(
//                           leading: CircleAvatar(
//                             backgroundColor: Colors.blue[100],
//                             child: Icon(
//                               Icons.event,
//                               color: Colors.blue,
//                             ),
//                           ),
//                           title: Text(event.title),
//                           subtitle: Text(event.formattedTime),
//                           trailing: IconButton(
//                             icon: const Icon(Icons.more_vert),
//                             onPressed: () {
//                               _showEventActions(event);
//                             },
//                           ),
//                           onTap: () {
//                             _showEventDetails(event);
//                           },
//                         ),
//                       );
//                     },
//                   ),
//           ),
//         ],
//       ),
//     );
//   }

//   void _showAddEventDialog() {
//     showDialog(
//       context: context,
//       builder: (context) {
//         return AlertDialog(
//           title: const Text('添加日程'),
//           content: const Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Text('添加日程功能明天实现'),
//               SizedBox(height: 10),
//               Text('我们将创建专门的表单页面'),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(context),
//               child: const Text('确定'),
//             ),
//           ],
//         );
//       },
//     );
//   }

//   void _showEventDetails(Event event) {
//     showDialog(
//       context: context,
//       builder: (context) {
//         return AlertDialog(
//           title: Text(event.title),
//           content: Column(
//             mainAxisSize: MainAxisSize.min,
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Text('时间: ${event.formattedTime}'),
//               const SizedBox(height: 10),
//               Text('备注: ${event.description.isNotEmpty ? event.description : "无"}'),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(context),
//               child: const Text('关闭'),
//             ),
//           ],
//         );
//       },
//     );
//   }
//   // 添加这个辅助方法
// List<Event> _getEventsForDay(DateTime day) {
//   // 将日期转换为只包含年月日的格式，忽略时间
//   final normalizedDay = DateTime(day.year, day.month, day.day);
  
//   // 查找匹配的事件
//   for (final entry in _events.entries) {
//     final eventDay = DateTime(entry.key.year, entry.key.month, entry.key.day);
//     if (isSameDay(eventDay, normalizedDay)) {
//       return entry.value;
//     }
//   }
//   return [];
// }
//   void _showEventActions(Event event) {
//     showModalBottomSheet(
//       context: context,
//       builder: (context) {
//         return Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             ListTile(
//               leading: const Icon(Icons.edit),
//               title: const Text('编辑'),
//               onTap: () {
//                 Navigator.pop(context);
//                 _showEditEventDialog(event);
//               },
//             ),
//             ListTile(
//               leading: const Icon(Icons.delete, color: Colors.red),
//               title: const Text('删除', style: TextStyle(color: Colors.red)),
//               onTap: () {
//                 Navigator.pop(context);
//                 _showDeleteConfirm(event);
//               },
//             ),
//           ],
//         );
//       },
//     );
//   }

//   void _showEditEventDialog(Event event) {
//     // 明天实现
//     showDialog(
//       context: context,
//       builder: (context) {
//         return AlertDialog(
//           title: const Text('编辑功能'),
//           content: const Text('编辑功能将在数据库完成后实现'),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(context),
//               child: const Text('确定'),
//             ),
//           ],
//         );
//       },
//     );
//   }

//   void _showDeleteConfirm(Event event) {
//     showDialog(
//       context: context,
//       builder: (context) {
//         return AlertDialog(
//           title: const Text('确认删除'),
//           content: Text('确定要删除 "${event.title}" 吗？'),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(context),
//               child: const Text('取消'),
//             ),
//             TextButton(
//               onPressed: () {
//                 setState(() {
//                   _selectedEvents.remove(event);
//                 });
//                 Navigator.pop(context);
//               },
//               child: const Text('删除', style: TextStyle(color: Colors.red)),
//             ),
//           ],
//         );
//       },
//     );
//   }
// }