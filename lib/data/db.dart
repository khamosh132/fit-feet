import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/format.dart';
import 'models.dart';

/// Everything is stored on the phone. No account, no server.
class DB {
  DB._(this._db);

  static late DB I;
  final Database _db;

  static Future<DB> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'fitfeet.db'),
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE workouts(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT, startMs INTEGER, endMs INTEGER, durationS INTEGER,
            distanceM REAL, kcal REAL, avgHr INTEGER, maxHr INTEGER, elevGainM REAL,
            route TEXT, splits TEXT, hr TEXT, sets TEXT,
            source TEXT, extId TEXT UNIQUE, title TEXT, strap INTEGER
          )''');
        await db.execute('CREATE INDEX w_start ON workouts(startMs)');
        await db.execute('''
          CREATE TABLE logs(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            kind TEXT, ts INTEGER, value REAL, extra TEXT
          )''');
        await db.execute('CREATE INDEX l_ts ON logs(kind, ts)');
        await db.execute('''
          CREATE TABLE days(
            day TEXT PRIMARY KEY,
            steps INTEGER, kcal REAL, distanceM REAL, floors INTEGER, activeMin INTEGER
          )''');
      },
    );
    I = DB._(db);
    return I;
  }

  // ---- Workouts ----
  Future<int> saveWorkout(Workout w) async {
    final row = w.toRow()..remove('id');
    if (w.id != null) {
      await _db.update('workouts', row, where: 'id = ?', whereArgs: [w.id]);
      return w.id!;
    }
    final id = await _db.insert('workouts', row, conflictAlgorithm: ConflictAlgorithm.ignore);
    w.id = id;
    return id;
  }

  Future<bool> hasExternal(String extId) async {
    final r = await _db.query('workouts', columns: ['id'], where: 'extId = ?', whereArgs: [extId], limit: 1);
    return r.isNotEmpty;
  }

  Future<List<Workout>> workouts({DateTime? from, DateTime? to, int? limit}) async {
    final where = <String>[];
    final args = <Object>[];
    if (from != null) {
      where.add('startMs >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('startMs < ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await _db.query(
      'workouts',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'startMs DESC',
      limit: limit,
    );
    return rows.map(Workout.fromRow).toList();
  }

  Future<Workout?> workout(int id) async {
    final r = await _db.query('workouts', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : Workout.fromRow(r.first);
  }

  Future<void> deleteWorkout(int id) => _db.delete('workouts', where: 'id = ?', whereArgs: [id]);

  // ---- Logs ----
  Future<int> addLog(LogEntry e) {
    final row = e.toRow()..remove('id');
    return _db.insert('logs', row);
  }

  Future<void> deleteLog(int id) => _db.delete('logs', where: 'id = ?', whereArgs: [id]);

  Future<List<LogEntry>> logs({LogKind? kind, DateTime? from, DateTime? to, int? limit}) async {
    final where = <String>[];
    final args = <Object>[];
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind.name);
    }
    if (from != null) {
      where.add('ts >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('ts < ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await _db.query(
      'logs',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'ts DESC',
      limit: limit,
    );
    return rows.map(LogEntry.fromRow).toList();
  }

  Future<double> logSum(LogKind kind, DateTime from, DateTime to) async {
    final r = await _db.rawQuery(
      'SELECT SUM(value) AS s FROM logs WHERE kind = ? AND ts >= ? AND ts < ?',
      [kind.name, from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return (r.first['s'] as num?)?.toDouble() ?? 0;
  }

  Future<LogEntry?> latestLog(LogKind kind) async {
    final l = await logs(kind: kind, limit: 1);
    return l.isEmpty ? null : l.first;
  }

  // ---- Days ----
  Future<void> saveDay(DaySummary d) =>
      _db.insert('days', d.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Map<String, DaySummary>> days(DateTime from, DateTime to) async {
    final rows = await _db.query(
      'days',
      where: 'day >= ? AND day <= ?',
      whereArgs: [dayKey(from), dayKey(to)],
    );
    return {for (final r in rows) r['day'] as String: DaySummary.fromRow(r)};
  }

  Future<List<DaySummary>> allDays() async {
    final rows = await _db.query('days', orderBy: 'day ASC');
    return rows.map(DaySummary.fromRow).toList();
  }
}
