import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Offline cache (v1). Five tables, all additive: `cache_meta`, `cache_areas`,
/// `cache_hotspots`, `pending_actions`, `settings`.
class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  static const int version = 1;

  static Future<AppDatabase> open({String? path}) async {
    final location = path ?? p.join(await getDatabasesPath(), 'saferoute.db');
    final database = await openDatabase(
      location,
      version: version,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE cache_meta (key TEXT PRIMARY KEY, value TEXT, updated_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE cache_areas (id INTEGER PRIMARY KEY, payload TEXT NOT NULL, updated_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE cache_hotspots (cell_id TEXT NOT NULL, year INTEGER NOT NULL, '
          'payload TEXT NOT NULL, updated_at INTEGER NOT NULL, PRIMARY KEY (cell_id, year))',
        );
        await db.execute(
          'CREATE TABLE pending_actions (id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'type TEXT NOT NULL, payload TEXT NOT NULL, created_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
    );
    return AppDatabase._(database);
  }

  Future<void> close() => _db.close();

  Future<void> setMeta(String key, String value) async {
    await _db.insert(
        'cache_meta',
        {
          'key': key,
          'value': value,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getMeta(String key) async {
    final rows = await _db.query(
      'cache_meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> saveAreas(List<Map<String, dynamic>> areas) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = _db.batch();
    for (final area in areas) {
      batch.insert(
          'cache_areas',
          {
            'id': area['id'],
            'payload': jsonEncode(area),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    await setMeta('areas.updated_at', now.toString());
  }

  Future<List<Map<String, dynamic>>> readAreas() async {
    final rows = await _db.query('cache_areas', orderBy: 'id');
    return rows
        .map(
          (row) => jsonDecode(row['payload'] as String) as Map<String, dynamic>,
        )
        .toList();
  }

  Future<void> saveHotspots(
    Map<String, dynamic> featureCollection,
    int year,
  ) async {
    final features = (featureCollection['features'] as List?) ?? const [];
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = _db.batch();
    for (final feature in features) {
      final item = feature as Map<String, dynamic>;
      final properties = (item['properties'] as Map).cast<String, dynamic>();
      batch.insert(
          'cache_hotspots',
          {
            'cell_id': properties['cell_id'],
            'year': properties['year'] ?? year,
            'payload': jsonEncode(item),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    await setMeta('hotspots.updated_at', now.toString());
  }

  Future<Map<String, dynamic>> readHotspots({int? year}) async {
    final rows = await _db.query(
      'cache_hotspots',
      where: year == null ? null : 'year = ?',
      whereArgs: year == null ? null : [year],
    );
    return {
      'type': 'FeatureCollection',
      'features': rows
          .map(
            (row) =>
                jsonDecode(row['payload'] as String) as Map<String, dynamic>,
          )
          .toList(),
    };
  }

  Future<int> queueAction(String type, Map<String, dynamic> payload) {
    return _db.insert('pending_actions', {
      'type': type,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>> readQueue() async {
    final rows = await _db.query('pending_actions', orderBy: 'id');
    return rows
        .map(
          (row) => {
            'id': row['id'],
            'type': row['type'],
            'payload': jsonDecode(row['payload'] as String),
          },
        )
        .toList();
  }

  Future<void> clearQueue() async => _db.delete('pending_actions');

  Future<void> putSetting(String key, String value) async {
    await _db.insert(
        'settings',
        {
          'key': key,
          'value': value,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getSetting(String key) async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> clearCachedMap() async {
    await _db.delete('cache_hotspots');
    await _db.delete('cache_areas');
    await _db.delete('cache_meta');
  }
}
