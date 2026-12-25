import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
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
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE content_items (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            url TEXT NOT NULL,
            thumbnail_url TEXT,
            source_name TEXT NOT NULL,
            type TEXT NOT NULL,
            doi TEXT,
            content_text TEXT,
            ai_summary TEXT,
            ai_explanation TEXT,
            notes TEXT,
            keywords TEXT,
            is_saved INTEGER NOT NULL DEFAULT 0,
            is_liked INTEGER NOT NULL DEFAULT 0,
            is_viewed INTEGER NOT NULL DEFAULT 0,
            viewed_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');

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
      },
    );
  }

  Future<void> seedInitialDataIfEmpty() async {
    final db = await database;
    final kwCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM keywords'),
    );
    if ((kwCount ?? 0) == 0) {
      try {
        final raw = await rootBundle.loadString('assets/seed/keywords.json');
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final list = decoded['keywords'] as List<dynamic>;
        final batch = db.batch();
        for (final item in list) {
          final kw = KeywordItem.fromMap(item as Map<String, dynamic>);
          batch.insert('keywords', kw.toMap(),
              conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        await batch.commit(noResult: true);
      } catch (_) {}
    }

    final itemCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM content_items'),
    );
    if ((itemCount ?? 0) == 0) {
      final now = DateTime.now();
      final samples = _sampleCuratedItems(now);
      final batch = db.batch();
      for (final item in samples) {
        batch.insert('content_items', item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    }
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

  Future<List<ContentItem>> searchLocalItems(String query,
      {ContentType? filterType}) async {
    final db = await database;
    final q = '%${query.trim()}%';
    String where = '(title LIKE ? OR source_name LIKE ? OR keywords LIKE ? OR doi LIKE ?)';
    final args = <dynamic>[q, q, q, q];
    if (filterType != null) {
      where += ' AND type = ?';
      args.add(filterType.dbValue);
    }
    final rows = await db.query(
      'content_items',
      where: where,
      whereArgs: args,
      orderBy: 'is_saved DESC, created_at DESC',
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
    final cutoff = DateTime.now().subtract(Duration(days: days)).toIso8601String();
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
    await seedInitialDataIfEmpty();
  }

  Future<Map<String, dynamic>> exportBackupJson() async {
    final items = await getAllItems();
    final keywords = await getAllKeywords();
    return {
      'app': 'lavexa',
      'version': 1,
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

  List<ContentItem> _sampleCuratedItems(DateTime now) {
    return [
      ContentItem(
        id: 'paper-attention-2017',
        title: 'Attention Is All You Need: Transformer Architectures in Modern AI',
        url: 'https://arxiv.org/abs/1706.03762',
        thumbnailUrl: 'https://images.unsplash.com/photo-1677442136019-21780ecad995?w=800',
        sourceName: 'NeurIPS / arXiv',
        type: ContentType.research,
        doi: '10.48550/arXiv.1706.03762',
        keywords: ['Artificial Intelligence', 'Machine Learning'],
        contentText: '''## Abstract
The dominant sequence transduction models are based on complex recurrent or convolutional neural networks that include an encoder and a decoder. The best performing models also connect the encoder and decoder through an attention mechanism.

We propose a new simple network architecture, the Transformer, based solely on attention mechanisms, dispensing with recurrence and convolutions entirely.

## Key Contributions
- **Self-Attention Mechanism**: Allows the model to weigh the importance of different words in a sequence regardless of their distance.
- **Parallelization**: Unlike RNNs, Transformers process all tokens simultaneously, drastically reducing training time.
- **Multi-Head Attention**: Enables the model to jointly attend to information from different representation subspaces.

## Conclusion
The Transformer generalizes well to other tasks and forms the foundation of modern Large Language Models.''',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      ContentItem(
        id: 'yt-3b1b-transformers',
        title: 'كيف تفهم شبكات المحولات (Transformers) بصرياً — 3Blue1Brown',
        url: 'https://www.youtube.com/watch?v=wjZofJX0v4M',
        thumbnailUrl: 'https://img.youtube.com/vi/wjZofJX0v4M/hqdefault.jpg',
        sourceName: 'YouTube',
        type: ContentType.video,
        keywords: ['Artificial Intelligence', 'Machine Learning'],
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ContentItem(
        id: 'article-deep-learning-notes',
        title: 'أساسيات التعلم العميق وبناء النماذج المعرفية',
        url: 'https://example.com/articles/deep-learning-basics',
        thumbnailUrl: 'https://images.unsplash.com/photo-1518770660439-4636190af475?w=800',
        sourceName: 'مدونة LAVEXA المعرفية',
        type: ContentType.article,
        keywords: ['Artificial Intelligence', 'Productivity & Learning'],
        contentText: '''## مقدمة
يمثل التعلم العميق (Deep Learning) نقلة نوعية في قدرة الحواسيب على استخلاص الأنماط المعقدة من البيانات غير المهيكلة مثل النصوص والصور والصوت.

## كيف تتعلم الشبكات العصبية؟
تعتمد الشبكات العصبية الاصطناعية على طبقات متتالية من العقد (Neurons) التي تقوم بضرب المدخلات في أوزان محددة وتمريرها عبر دوال تفعيل غير خطية.

### خطوات التدريب الأساسية:
- **التمرير الأمامي (Forward Pass)**: حساب التوقعات انطلاقاً من المدخلات.
- **حساب الخسارة (Loss Function)**: قياس الفرق بين توقع النموذج والنتيجة الحقيقية.
- **الانتشار العكسي (Backpropagation)**: تعديل الأوزان لتقليل الخطأ في الدورات القادمة.

## الخلاصة
فهم هذه المبادئ الأساسية يساعدك على بناء أنظمة ذكية أكثر كفاءة وموثوقية.''',
        createdAt: now.subtract(const Duration(hours: 9)),
      ),
      ContentItem(
        id: 'short-quantum-explained',
        title: 'الحوسبة الكمومية في 60 ثانية: ما هو الكيوبت؟',
        url: 'https://www.youtube.com/shorts/JhHMJCUmq28',
        thumbnailUrl: 'https://img.youtube.com/vi/JhHMJCUmq28/hqdefault.jpg',
        sourceName: 'YouTube Shorts',
        type: ContentType.short,
        keywords: ['Quantum Computing'],
        createdAt: now.subtract(const Duration(hours: 12)),
      ),
      ContentItem(
        id: 'paper-neuroplasticity-2024',
        title: 'Neuroplasticity and Spaced Repetition in Adult Skill Acquisition',
        url: 'https://doi.org/10.1038/s41593-024-01500-1',
        thumbnailUrl: 'https://images.unsplash.com/photo-1559757175-5700dde675bc?w=800',
        sourceName: 'Nature Neuroscience',
        type: ContentType.research,
        doi: '10.1038/s41593-024-01500-1',
        keywords: ['Neuroscience', 'Cognitive Psychology', 'Productivity & Learning'],
        contentText: '''## Overview
Spaced repetition leverages the spacing effect to strengthen synaptic connections during memory consolidation.

## Findings
- **Synaptic Consolidation**: Distributed practice sessions produce stronger long-term potentiation (LTP) than massed cramming.
- **Sleep-Dependent Replay**: Hippocampal-neocortical dialogue during slow-wave sleep stabilizes newly encoded schemas.

## Practical Implication
Reviewing core concepts at expanding intervals maximizes retention with minimal total study time.''',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }
}
