import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'package:henji/core/security/security_service.dart';
import 'package:henji/data/datasources/local/migrations/migrations.dart';
import 'package:henji/data/models/diary_model.dart';
import 'package:henji/data/models/diary_version_model.dart';
import 'package:henji/data/models/tag_model.dart';
import 'package:henji/domain/entities/diary_entity.dart';
import 'package:henji/domain/entities/diary_version_entity.dart';
import 'package:henji/domain/entities/tag_entity.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';

/// SQLCipher 加密数据库 Helper（单例，经 get_it 注入）。
///
/// 安全性：数据库文件经 SQLCipher AES-256 透明加密，口令为
/// SecurityService 根密钥的十六进制形式（root key hex，64 字符）。
/// 验收标准 3.1：常规 SQLite 工具打开 .db 必须呈现乱码。
///
/// 可扩展性：
/// - `diaries.book_id` / `diary_versions.book_id` 预留多账本；
/// - `extra_data` JSON 列承载未来元数据（录音/地理/AI 评分）；
/// - 升级走 [kMigrations] 模块化映射，onUpgrade 零 switch-case。
class DatabaseHelper {
  DatabaseHelper({required SecurityService securityService})
      : _security = securityService;

  final SecurityService _security;

  static const String dbName = 'henji_diary.db';

  /// 当前 schema 版本；每次发新版 +1，并在 kMigrations 登记脚本。
  static const int dbVersion = 1;

  Database? _db;

  /// 获取（惰性打开）数据库实例。
  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    return _open();
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, dbName);
    final password = await _security.databasePassword;

    _db = await openDatabase(
      path,
      version: dbVersion,
      password: password,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  /// 数据库文件绝对路径（备份管道读取字节用）。
  Future<String> databaseFilePath() async {
    final dir = await getDatabasesPath();
    return p.join(dir, dbName);
  }

  Future<void> close() async {
    final existing = _db;
    if (existing != null && existing.isOpen) await existing.close();
    _db = null;
  }

  // =========================================================================
  // Schema 生命周期
  // =========================================================================

  Future<void> _onConfigure(Database db) async {
    // 级联删除外键（版本快照/标签关联随日记删除）
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    for (final statement in kBaseSchemaScript) {
      await db.execute(statement);
    }
  }

  /// 模块化迁移：按版本号从 old+1 线性回放 kMigrations 映射，无 switch-case。
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      final scripts = kMigrations[version];
      if (scripts == null) continue;
      final batch = db.batch();
      for (final script in scripts) {
        batch.execute(script);
      }
      await batch.commit(noResult: true);
    }
  }

  // =========================================================================
  // 写入：日记保存（主表 upsert + 版本快照 + 标签关联重建，单事务）
  // =========================================================================

  Future<DiaryEntity> saveDiary(DiaryEntity diary,
      {bool createVersion = true}) async {
    final db = await database;
    final model = DiaryModel.fromEntity(diary);

    await db.transaction((txn) async {
      // 1. 主表 upsert（INSERT OR REPLACE：以 id 为幂等键）
      await txn.insert(
        'diaries',
        model.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // 2. 版本快照（PRD 2.3.5：手动保存/大版本修改/退出编辑时写入）
      if (createVersion) {
        final snapshot = DiaryVersionModel(
          id: '${diary.id}@${diary.updatedAt?.millisecondsSinceEpoch ?? 0}',
          diaryId: diary.id,
          bookId: diary.bookId,
          deltaJson: diary.deltaJson,
          plainText: diary.plainText,
          wordCount: diary.wordCount,
          createdAt: diary.updatedAt ?? DateTime.now(),
          extraData: const {},
        );
        await txn.insert(
          'diary_versions',
          snapshot.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      // 3. 标签关联重建（多对多，先清后写保证幂等）
      await txn
          .delete('diary_tags', where: 'diary_id = ?', whereArgs: [diary.id]);
      for (final tagId in diary.tagIds) {
        await txn.insert(
          'diary_tags',
          {'diary_id': diary.id, 'tag_id': tagId},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });

    return diary;
  }

  // =========================================================================
  // 读取：主键 / 组合筛选 / 历史上的今天
  // =========================================================================

  Future<DiaryEntity?> getDiary(String id, {String? bookId}) async {
    final db = await database;
    final rows = await db.query(
      'diaries',
      where: 'id = ?${bookId != null ? ' AND book_id = ?' : ''}',
      whereArgs: bookId != null ? [id, bookId] : [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final diary = DiaryModel.fromRow(rows.first).toEntity();
    return _attachTagIds(db, diary);
  }

  /// 高性能组合查询（PRD 2.2.4 / 验收 3.1：1000+ 条毫秒级）：
  /// - 全文关键词：标题/纯文本 LIKE（命中 idx_diaries_plain_text）；
  /// - 日期区间：updated_at BETWEEN；
  /// - 多级标签：递归 CTE 展开子孙标签后 JOIN diary_tags；
  /// - 以上条件 AND 组合，参数化防注入。
  Future<List<DiaryEntity>> queryDiaries(DiaryQuery query) async {
    final db = await database;

    final where = <String>['book_id = ?'];
    final args = <Object?>[query.bookId];

    if (!query.includeDeleted) {
      where.add('deleted_at IS NULL');
    }
    if (query.keyword != null && query.keyword!.trim().isNotEmpty) {
      final kw = '%${query.keyword!.trim()}%';
      where.add('(title LIKE ? OR plain_text LIKE ?)');
      args..add(kw)..add(kw);
    }
    if (query.startDate != null) {
      where.add('updated_at >= ?');
      args.add(query.startDate!.millisecondsSinceEpoch);
    }
    if (query.endDate != null) {
      where.add('updated_at <= ?');
      args.add(query.endDate!.millisecondsSinceEpoch);
    }
    if (query.tagIds.isNotEmpty) {
      // 递归 CTE：从选中标签向下级联展开全部子孙标签
      where.add(
        'id IN (SELECT diary_id FROM diary_tags WHERE tag_id IN ('
        'WITH RECURSIVE tag_tree(tid) AS ('
        'SELECT id FROM tags WHERE id IN (${query.tagIds.map((_) => '?').join(',')}) '
        'UNION ALL '
        'SELECT t.id FROM tags t JOIN tag_tree tt ON t.parent_id = tt.tid) '
        'SELECT tid FROM tag_tree))',
      );
      args.addAll(query.tagIds);
    }

    final rows = await db.query(
      'diaries',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'updated_at DESC',
      limit: query.limit,
      offset: query.offset,
    );

    final diaries = rows.map(DiaryModel.fromRow).map((m) => m.toEntity()).toList();
    if (diaries.isEmpty) return diaries;
    return _attachTagIdsBulk(db, diaries);
  }

  Future<List<DiaryEntity>> queryOnThisDay(DateTime today,
      {String? bookId}) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT * FROM diaries
      WHERE book_id = ?
        AND deleted_at IS NULL
        AND strftime('%m-%d', updated_at / 1000, 'unixepoch', 'localtime') = ?
      ORDER BY updated_at DESC
      ''',
      [bookId ?? DiaryEntity.defaultBookId, _mmdd(today)],
    );
    final diaries =
        rows.map(DiaryModel.fromRow).map((m) => m.toEntity()).toList();
    if (diaries.isEmpty) return diaries;
    return _attachTagIdsBulk(db, diaries);
  }

  String _mmdd(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(date.month)}-${two(date.day)}';
  }

  // =========================================================================
  // 软删除 / 恢复
  // =========================================================================

  Future<void> softDelete(String id) async {
    final db = await database;
    await db.update(
      'diaries',
      {'deleted_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> restore(String id) async {
    final db = await database;
    await db.update(
      'diaries',
      {'deleted_at': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // =========================================================================
  // 标签
  // =========================================================================

  Future<List<TagEntity>> listTags() async {
    final db = await database;
    final rows = await db.query('tags', orderBy: 'sort_order ASC, name ASC');
    return rows.map(TagModel.fromRow).map((m) => m.toEntity()).toList();
  }

  Future<TagEntity> createTag(String name,
      {String? parentId, String? colorHex}) async {
    final db = await database;
    final model = TagModel.newTag(name, parentId: parentId, colorHex: colorHex);
    await db.insert(
      'tags',
      model.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return model.toEntity();
  }

  // =========================================================================
  // 版本历史
  // =========================================================================

  Future<List<DiaryVersionEntity>> listVersions(String diaryId) async {
    final db = await database;
    final rows = await db.query(
      'diary_versions',
      where: 'diary_id = ?',
      whereArgs: [diaryId],
      orderBy: 'created_at DESC',
    );
    return rows.map(DiaryVersionModel.fromRow).map((m) => m.toEntity()).toList();
  }

  Future<DiaryVersionEntity> getVersion(String versionId) async {
    final db = await database;
    final rows = await db.query(
      'diary_versions',
      where: 'id = ?',
      whereArgs: [versionId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('版本不存在: $versionId');
    }
    return DiaryVersionModel.fromRow(rows.first).toEntity();
  }

  /// 一键回滚：先为当前内容写「回滚前快照」，再以历史版本覆盖主表。
  /// （回滚本身可再撤销；退出编辑器时同样会按流程产生新版本。）
  Future<DiaryEntity> rollbackToVersion(String versionId) async {
    final version = await getVersion(versionId);
    final current = await getDiary(version.diaryId);
    if (current == null) {
      throw StateError('日记不存在: ${version.diaryId}');
    }

    // 当前内容留底（createVersion=false，避免与回滚动作混淆产生两条）
    await saveDiary(current, createVersion: true);

    final rolledBack = current.copyWith(
      deltaJson: version.deltaJson,
      plainText: version.plainText,
      wordCount: version.wordCount,
      summary: DiaryEntity.buildSummary(version.plainText),
      updatedAt: DateTime.now(),
    );
    return saveDiary(rolledBack, createVersion: false);
  }

  // =========================================================================
  // 首图提取（卡片缩略图）
  // =========================================================================

  /// 从 Delta JSON 中提取第一个图片 embed 的 dataURL；无图返回 null。
  String? extractFirstImageDataUrl(DiaryEntity diary) {
    try {
      final delta = jsonDecode(diary.deltaJson);
      if (delta is! List) return null;
      for (final op in delta) {
        if (op is Map && op['insert'] is Map) {
          final insert = op['insert'] as Map;
          final image = insert['image'];
          if (image is String && image.isNotEmpty) return image;
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  // =========================================================================
  // 内部：标签关联装配
  // =========================================================================

  Future<DiaryEntity> _attachTagIds(Database db, DiaryEntity diary) async {
    final rows = await db.query(
      'diary_tags',
      columns: ['tag_id'],
      where: 'diary_id = ?',
      whereArgs: [diary.id],
    );
    return diary.copyWith(tagIds: rows.map((r) => r['tag_id'] as String).toList());
  }

  Future<List<DiaryEntity>> _attachTagIdsBulk(
    Database db,
    List<DiaryEntity> diaries,
  ) async {
    final ids = diaries.map((d) => d.id).toList();
    final rows = await db.query(
      'diary_tags',
      where: 'diary_id IN (${ids.map((_) => '?').join(',')})',
      whereArgs: ids,
    );
    final byDiary = <String, List<String>>{};
    for (final row in rows) {
      byDiary
          .putIfAbsent(row['diary_id'] as String, () => [])
          .add(row['tag_id'] as String);
    }
    return diaries
        .map((d) => d.copyWith(tagIds: byDiary[d.id] ?? const []))
        .toList();
  }
}
