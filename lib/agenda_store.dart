import 'package:sqflite/sqflite.dart';

final lastAgendaDay = DateTime(2200, 12, 31);

String dayKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

class AgendaItem {
  const AgendaItem({
    this.id,
    required this.title,
    required this.date,
    this.minuteOfDay,
    this.done = false,
  });

  final int? id;
  final String title;
  final DateTime date;
  final int? minuteOfDay;
  final bool done;

  DateTime? get scheduledAt {
    final minute = minuteOfDay;
    if (minute == null) return null;
    return DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60);
  }

  DateTime? get reminderAt => done ? null : scheduledAt;

  AgendaItem onDate(DateTime newDate) => AgendaItem(
    id: id,
    title: title,
    date: newDate,
    minuteOfDay: minuteOfDay,
    done: done,
  );

  AgendaItem withDone(bool value) => AgendaItem(
    id: id,
    title: title,
    date: date,
    minuteOfDay: minuteOfDay,
    done: value,
  );
}

class Habit {
  const Habit({required this.id, required this.title, this.completedOn});

  final int id;
  final String title;
  final String? completedOn;
}

class AgendaStore {
  Database? _database;

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      '$directory/gunluk.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE agenda (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            day TEXT NOT NULL,
            minute INTEGER,
            done INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE habits (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            completed_on TEXT
          )
        ''');
      },
    );
  }

  Future<Database> get _db async => _database ??= await _open();

  Future<List<AgendaItem>> readItems() async {
    final rows = await (await _db).query(
      'agenda',
      orderBy: 'day, minute IS NULL, minute, id',
    );
    return [
      for (final row in rows)
        AgendaItem(
          id: row['id'] as int,
          title: row['title'] as String,
          date: DateTime.parse(row['day'] as String),
          minuteOfDay: row['minute'] as int?,
          done: row['done'] == 1,
        ),
    ];
  }

  Future<void> saveItem(AgendaItem item) async {
    final db = await _db;
    final values = {
      'title': item.title,
      'day': dayKey(item.date),
      'minute': item.minuteOfDay,
      'done': item.done ? 1 : 0,
    };
    if (item.id == null) {
      await db.insert('agenda', values);
    } else {
      await db.update('agenda', values, where: 'id = ?', whereArgs: [item.id]);
    }
  }

  Future<void> deleteItem(int id) async {
    await (await _db).delete('agenda', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Habit>> readHabits() async {
    final rows = await (await _db).query('habits', orderBy: 'id');
    return [
      for (final row in rows)
        Habit(
          id: row['id'] as int,
          title: row['title'] as String,
          completedOn: row['completed_on'] as String?,
        ),
    ];
  }

  Future<void> addHabit(String title) async {
    await (await _db).insert('habits', {'title': title});
  }

  Future<void> deleteHabit(int id) async {
    await (await _db).delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setHabitDone(int id, String? completedOn) async {
    await (await _db).update(
      'habits',
      {'completed_on': completedOn},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
