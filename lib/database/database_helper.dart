import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/event.dart';

class DatabaseHelper {
  // 单例模式，确保只有一个数据库实例
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // 初始化数据库
  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'calendar_app.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE events(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            description TEXT,
            is_all_day INTEGER DEFAULT 0,
            reminder_minutes INTEGER DEFAULT 0,
            created_at TEXT DEFAULT CURRENT_TIMESTAMP
          )
        ''');
        print('✅ 数据库表创建成功');
      },
      onOpen: (db) {
        print('📂 数据库连接成功');
      },
    );
  }

  // 插入事件
  Future<int> insertEvent(Event event) async {
    final db = await database;
    return await db.insert('events', event.toMap());
  }

  // 查询某一天的所有事件
  Future<List<Event>> getEventsByDate(DateTime date) async {
    final db = await database;
    
    // 将日期标准化为当天的开始和结束
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);
    
    final maps = await db.query(
      'events',
      where: 'start_time BETWEEN ? AND ?',
      whereArgs: [
        startOfDay.toIso8601String(),
        endOfDay.toIso8601String(),
      ],
      orderBy: 'start_time ASC',
    );
    
    return List.generate(maps.length, (i) => Event.fromMap(maps[i]));
  }

  // 查询所有事件（按开始时间排序）
  Future<List<Event>> getAllEvents() async {
    final db = await database;
    final maps = await db.query(
      'events',
      orderBy: 'start_time ASC',
    );
    return List.generate(maps.length, (i) => Event.fromMap(maps[i]));
  }

  // 更新事件
  Future<int> updateEvent(Event event) async {
    final db = await database;
    return await db.update(
      'events',
      event.toMap(),
      where: 'id = ?',
      whereArgs: [event.id],
    );
  }

  // 删除事件
  Future<int> deleteEvent(String id) async {
    final db = await database;
    return await db.delete(
      'events',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // 删除某一天的所有事件
  Future<int> deleteEventsByDate(DateTime date) async {
    final db = await database;
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);
    
    return await db.delete(
      'events',
      where: 'start_time BETWEEN ? AND ?',
      whereArgs: [
        startOfDay.toIso8601String(),
        endOfDay.toIso8601String(),
      ],
    );
  }

  // 获取有事件的日期（用于日历标记）
  Future<List<DateTime>> getEventDates() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT DISTINCT 
        date(start_time) as event_date
      FROM events
      ORDER BY event_date
    ''');
    
    return maps.map((map) {
      final dateStr = map['event_date'] as String;
      return DateTime.parse(dateStr);
    }).toList();
  }

  // 清空所有事件（开发调试用）
  Future<int> clearAllEvents() async {
    final db = await database;
    return await db.delete('events');
  }

  // 关闭数据库
  Future<void> close() async {
    final db = await database;
    await db.close();
    print('🔒 数据库已关闭');
  }
}