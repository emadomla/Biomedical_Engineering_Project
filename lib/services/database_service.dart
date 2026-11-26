import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/vital_reading.dart';

class UserVitalStats {
  const UserVitalStats({
    required this.totalCount,
    required this.alertCount,
    this.avgBpm,
    this.minBpm,
    this.maxBpm,
    this.avgSpo2,
    this.minSpo2,
  });

  final int totalCount;
  final int alertCount;
  final double? avgBpm;
  final int? minBpm;
  final int? maxBpm;
  final double? avgSpo2;
  final double? minSpo2;
}

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'vital_pulse.db');
    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE readings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL,
            timestamp_ms INTEGER NOT NULL,
            bpm INTEGER,
            spo2 REAL,
            is_spo2_estimated INTEGER NOT NULL DEFAULT 0,
            ir INTEGER NOT NULL DEFAULT 0,
            red INTEGER NOT NULL DEFAULT 0,
            ecg_avg INTEGER,
            finger_present INTEGER NOT NULL DEFAULT 0,
            ecg_leads_off INTEGER NOT NULL DEFAULT 1,
            alert_severity INTEGER NOT NULL DEFAULT 0,
            alert_summary TEXT
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_readings_user_time ON readings (username, timestamp_ms DESC)',
        );
      },
    );
    return _db!;
  }

  Future<int> insertReading(VitalReading reading) async {
    final db = await database;
    return db.insert('readings', reading.toDbMap());
  }

  Future<List<VitalReading>> getReadingsForUser(
    String username, {
    int limit = 200,
    Duration? since,
  }) async {
    final db = await database;
    final whereArgs = <Object>[username];
    var whereClause = 'username = ?';

    if (since != null) {
      final minTime = DateTime.now().subtract(since).millisecondsSinceEpoch;
      whereClause += ' AND timestamp_ms >= ?';
      whereArgs.add(minTime);
    }

    final rows = await db.query(
      'readings',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(VitalReading.fromDbMap).toList();
  }

  Future<UserVitalStats> getStatsForUser(String username) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS total_count,
        SUM(CASE WHEN alert_severity > 0 THEN 1 ELSE 0 END) AS alert_count,
        AVG(bpm) AS avg_bpm,
        MIN(bpm) AS min_bpm,
        MAX(bpm) AS max_bpm,
        AVG(spo2) AS avg_spo2,
        MIN(spo2) AS min_spo2
      FROM readings
      WHERE username = ?
      ''',
      <Object>[username],
    );

    if (rows.isEmpty) {
      return const UserVitalStats(totalCount: 0, alertCount: 0);
    }
    final r = rows.first;
    return UserVitalStats(
      totalCount: (r['total_count'] as int?) ?? 0,
      alertCount: (r['alert_count'] as int?) ?? 0,
      avgBpm: (r['avg_bpm'] as num?)?.toDouble(),
      minBpm: r['min_bpm'] as int?,
      maxBpm: r['max_bpm'] as int?,
      avgSpo2: (r['avg_spo2'] as num?)?.toDouble(),
      minSpo2: (r['min_spo2'] as num?)?.toDouble(),
    );
  }

  Future<void> deleteReading(int id) async {
    final db = await database;
    await db.delete('readings', where: 'id = ?', whereArgs: <Object>[id]);
  }

  Future<void> clearHistoryForUser(String username) async {
    final db = await database;
    await db.delete(
      'readings',
      where: 'username = ?',
      whereArgs: <Object>[username],
    );
  }
}
