import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Database? _cachedDb;

/// Opens the SQLite database with indexed notes, AI cache, and SWR announcement cache.
Future<Database> openNotesDb({
  String dbName = 'clean_architecture_notes.db',
}) async {
  if (_cachedDb != null && _cachedDb!.isOpen) {
    return _cachedDb!;
  }

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWebNoWebWorker;
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: createNotesSchema,
        onUpgrade: upgradeNotesSchema,
      ),
    );
    _cachedDb = db;
    return db;
  }

  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final dir = await getDatabasesPath();
  final db = await openDatabase(
    p.join(dir, dbName),
    version: 3,
    onCreate: createNotesSchema,
    onUpgrade: upgradeNotesSchema,
  );
  _cachedDb = db;
  return db;
}

/// Creates indexed notes, AI cache, and announcement SWR cache tables.
Future<void> createNotesSchema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE notes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      body TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL,
      dirty INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await _createPerfIndexesAndCaches(db);
}

/// Upgrades schema across database versions cleanly.
Future<void> upgradeNotesSchema(
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 3) {
    await _createPerfIndexesAndCaches(db);
  }
}

Future<void> _createPerfIndexesAndCaches(Database db) async {
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_notes_updated_at ON notes(updated_at DESC)',
  );
  await db.execute('''
    CREATE TABLE IF NOT EXISTS ai_cache(
      prompt_key TEXT PRIMARY KEY,
      response_text TEXT NOT NULL,
      created_at TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_announcements(
      id INTEGER PRIMARY KEY,
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      category TEXT NOT NULL,
      published_at TEXT NOT NULL,
      is_urgent INTEGER NOT NULL DEFAULT 0,
      cached_at TEXT NOT NULL
    )
  ''');
}

/// Closes cached database instance (used during test cleanup).
Future<void> closeNotesDb() async {
  if (_cachedDb != null && _cachedDb!.isOpen) {
    await _cachedDb!.close();
    _cachedDb = null;
  }
}
