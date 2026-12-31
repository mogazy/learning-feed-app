import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/content_item.dart';
import '../models/keyword_item.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'osool.db');

    return openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE content_items (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            url TEXT NOT NULL,
            pdf_url TEXT,
            thumbnail_url TEXT,
            source_name TEXT NOT NULL,
            type TEXT NOT NULL,
            doi TEXT,
            authors TEXT,
            published_date TEXT,
            content_text TEXT,
            ai_summary TEXT,
            ai_explanation TEXT,
            notes TEXT,
            keywords TEXT,
            is_saved INTEGER NOT NULL DEFAULT 0,
            is_downloaded INTEGER NOT NULL DEFAULT 0,
            is_liked INTEGER NOT NULL DEFAULT 0,
            is_viewed INTEGER NOT NULL DEFAULT 0,
            viewed_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_content_items_url ON content_items(url)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_content_items_created_at ON content_items(created_at)',
        );

        await db.execute('''
          CREATE TABLE keywords (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            term TEXT NOT NULL UNIQUE,
            term_ar TEXT NOT NULL,
            weight REAL NOT NULL DEFAULT 1.0,
            muted INTEGER NOT NULL DEFAULT 0,
            category TEXT NOT NULL DEFAULT 'general'
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE content_items ADD COLUMN notes TEXT');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE content_items ADD COLUMN authors TEXT');
          await db.execute('ALTER TABLE content_items ADD COLUMN published_date TEXT');
          await db.execute(
            'ALTER TABLE content_items ADD COLUMN is_downloaded INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 4) {
          await db.execute('ALTER TABLE content_items ADD COLUMN pdf_url TEXT');
        }
        if (oldVersion < 5) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_content_items_url ON content_items(url)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_content_items_created_at ON content_items(created_at)',
          );
        }
      },
    );
  }

  Future<List<ContentItem>> getAllItems() async {
    final db = await database;
    final rows = await db.query('content_items', orderBy: 'created_at DESC');
    return rows.map(ContentItem.fromMap).toList();
  }

  Future<List<ContentItem>> getSavedItems() async {
    final db = await database;
    final rows = await db.query(
      'content_items',
      where: 'is_saved = 1',
      orderBy: 'created_at DESC',
    );
    return rows.map(ContentItem.fromMap).toList();
  }

  Future<List<ContentItem>> getDownloadedItems() async {
    final db = await database;
    final rows = await db.query(
      'content_items',
      where: 'is_downloaded = 1',
      orderBy: 'created_at DESC',
    );
    return rows.map(ContentItem.fromMap).toList();
  }

  Future<List<ContentItem>> searchLocalItems(String query,
      {ContentType? filterType}) async {
    final db = await database;
    final q = '%${query.trim()}%';
    String where =
        '(title LIKE ? OR source_name LIKE ? OR keywords LIKE ? OR doi LIKE ? OR notes LIKE ?)';
    final args = <dynamic>[q, q, q, q, q];
    if (filterType != null) {
      where += ' AND type = ?';
      args.add(filterType.dbValue);
    }
    final rows = await db.query(
      'content_items',
      where: where,
      whereArgs: args,
      orderBy: 'is_saved DESC, is_downloaded DESC, created_at DESC',
    );
    return rows.map(ContentItem.fromMap).toList();
  }

  Future<void> upsertItem(ContentItem item) async {
    final db = await database;
    await db.insert(
      'content_items',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Caches live feed items without overwriting local user flags (saved, downloaded, liked, viewed, notes, AI).
  Future<void> cacheLiveItems(List<ContentItem> incoming) async {
    if (incoming.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final item in incoming) {
        final existingRows = await txn.query(
          'content_items',
          where: 'id = ? OR url = ?',
          whereArgs: [item.id, item.url],
          limit: 1,
        );
        if (existingRows.isNotEmpty) {
          final existing = ContentItem.fromMap(existingRows.first);
          final merged = item.copyWith(
            id: existing.id,
            isSaved: existing.isSaved,
            isDownloaded: existing.isDownloaded,
            isLiked: existing.isLiked,
            isViewed: existing.isViewed,
            viewedAt: existing.viewedAt,
            notes: existing.notes,
            aiSummary: existing.aiSummary,
            aiExplanation: existing.aiExplanation,
            contentText: (existing.contentText != null &&
                    existing.contentText!.length >
                        (item.contentText?.length ?? 0))
                ? existing.contentText
                : item.contentText,
          );
          await txn.insert(
            'content_items',
            merged.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else {
          await txn.insert(
            'content_items',
            item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });
    await pruneExcessFeedCache();
  }

  /// Caps non-pinned cached feed items to [maxItems] so offline users have recent posts without bloating storage.
  Future<void> pruneExcessFeedCache({int maxItems = 80}) async {
    final db = await database;
    await db.rawDelete('''
      DELETE FROM content_items
      WHERE is_saved = 0 AND is_downloaded = 0 AND is_liked = 0
        AND (notes IS NULL OR notes = '')
        AND id NOT IN (
          SELECT id FROM content_items
          WHERE is_saved = 0 AND is_downloaded = 0 AND is_liked = 0
            AND (notes IS NULL OR notes = '')
          ORDER BY rowid DESC
          LIMIT ?
        )
    ''', [maxItems]);
  }

  /// Cleans browsing history and temporary cache older than [retentionDays].
  /// Never deletes Downloads, Saved/Bookmarks, Liked, or noted items.
  Future<void> applyAutoDeletePolicy(int retentionDays) async {
    if (retentionDays <= 0) return;
    final db = await database;
    final cutoff = DateTime.now()
        .subtract(Duration(days: retentionDays))
        .toIso8601String();
    await db.delete(
      'content_items',
      where:
          'is_saved = 0 AND is_downloaded = 0 AND is_liked = 0 AND (notes IS NULL OR notes = "") AND (viewed_at IS NOT NULL AND viewed_at < ?)',
      whereArgs: [cutoff],
    );
  }

  /// Clears unpinned/non-user-saved feed cache when interests change so fresh items take over.
  Future<void> clearNonPinnedFeedCache() async {
    final db = await database;
    await db.delete(
      'content_items',
      where:
          'is_saved = 0 AND is_downloaded = 0 AND is_liked = 0 AND (notes IS NULL OR notes = "")',
    );
  }

  Future<void> updateCachedAi(
    String itemId, {
    String? summary,
    String? explanation,
  }) async {
    final db = await database;
    final updates = <String, dynamic>{};
    if (summary != null) updates['ai_summary'] = summary;
    if (explanation != null) updates['ai_explanation'] = explanation;
    if (updates.isEmpty) return;
    await db.update(
      'content_items',
      updates,
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<List<KeywordItem>> getAllKeywords() async {
    final db = await database;
    final rows = await db.query('keywords', orderBy: 'weight DESC, id ASC');
    return rows.map(KeywordItem.fromMap).toList();
  }

  Future<void> upsertKeyword(KeywordItem kw) async {
    final db = await database;
    await db.insert(
      'keywords',
      kw.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteKeyword(int id) async {
    final db = await database;
    await db.delete('keywords', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> adjustKeywordWeights(List<String> terms, double delta) async {
    if (terms.isEmpty) return;
    final db = await database;
    for (final term in terms) {
      final rows = await db.query(
        'keywords',
        where: 'LOWER(term) = LOWER(?) OR term_ar = ?',
        whereArgs: [term, term],
      );
      if (rows.isNotEmpty) {
        final existing = KeywordItem.fromMap(rows.first);
        final nextWeight = (existing.weight + delta).clamp(0.1, 10.0);
        await db.update(
          'keywords',
          {'weight': nextWeight},
          where: 'id = ?',
          whereArgs: [existing.id],
        );
      }
    }
  }

  Future<void> clearOldHistory(int days) async {
    if (days <= 0) return;
    final db = await database;
    final cutoff =
        DateTime.now().subtract(Duration(days: days)).toIso8601String();
    await db.update(
      'content_items',
      {'is_viewed': 0, 'viewed_at': null},
      where: 'is_viewed = 1 AND viewed_at IS NOT NULL AND viewed_at < ?',
      whereArgs: [cutoff],
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('content_items');
    await db.delete('keywords');
  }

  Future<Map<String, dynamic>> exportBackupJson() async {
    final items = await getAllItems();
    final keywords = await getAllKeywords();
    return {
      'app': 'lavexa',
      'version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'content_items': items.map((e) => e.toMap()).toList(),
      'keywords': keywords.map((e) => e.toMap()).toList(),
    };
  }

  Future<void> importBackupJson(Map<String, dynamic> data) async {
    final db = await database;
    await db.transaction((txn) async {
      if (data['keywords'] is List) {
        for (final rawKw in data['keywords'] as List) {
          final kw = KeywordItem.fromMap(rawKw as Map<String, dynamic>);
          await txn.insert(
            'keywords',
            kw.copyWith(id: null).toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (data['content_items'] is List) {
        for (final rawItem in data['content_items'] as List) {
          final item = ContentItem.fromMap(rawItem as Map<String, dynamic>);
          await txn.insert(
            'content_items',
            item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }
}
