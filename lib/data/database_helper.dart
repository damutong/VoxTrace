import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// 本地 SQLite 数据库管理（100% 本地存储，开启外键级联删除）
class DatabaseHelper {
  DatabaseHelper({
    DatabaseFactory? factoryOverride,
    String? customDbPath,
  })  : _factoryOverride = factoryOverride,
        _customDbPath = customDbPath;

  static final DatabaseHelper instance = DatabaseHelper();

  final DatabaseFactory? _factoryOverride;
  final String? _customDbPath;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final DatabaseFactory factory = _factoryOverride ?? databaseFactory;
    final String path = _customDbPath ??
        p.join(await factory.getDatabasesPath(), 'voxtrace.db');

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (Database db) async {
          // 必须显式启用外键约束，确保删除 memo 时自动级联清理 transcript_segments
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE memos (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              duration_sec INTEGER NOT NULL,
              audio_path TEXT NOT NULL,
              source_type TEXT NOT NULL,
              status TEXT NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE transcript_segments (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              memo_id TEXT NOT NULL,
              start_sec REAL NOT NULL,
              text TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              FOREIGN KEY (memo_id) REFERENCES memos(id) ON DELETE CASCADE
            )
          ''');

          await db.execute(
            'CREATE INDEX idx_memos_created_at ON memos(created_at DESC)',
          );
          await db.execute(
            'CREATE INDEX idx_segments_memo_order ON transcript_segments(memo_id, sort_order ASC)',
          );

          await db.execute('''
            CREATE TABLE app_meta (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );
  }

  Future<void> close() async {
    final Database? current = _db;
    _db = null;
    if (current != null && current.isOpen) {
      await current.close();
    }
  }
}
