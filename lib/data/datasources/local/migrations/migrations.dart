/// 模块化数据库迁移注册表。
///
/// 架构铁律：**禁止在 onUpgrade 中堆砌 switch-case**。
/// 所有版本升级以 `目标版本号 → 升级脚本列表` 的形式登记于此，
/// DatabaseHelper 的 onUpgrade 按版本号逐级线性回放：
///
/// ```text
/// oldVersion=1, newVersion=3  ⇒  回放 kMigrations[2] 再回放 kMigrations[3]
/// ```
///
/// 新增迁移步骤：
/// 1. DatabaseHelper.dbVersion + 1；
/// 2. 在此登记 `dbVersion: [sql...]`（可混合 DDL/DML）。
library;

/// v1 基础建表脚本（onCreate 执行）。
///
/// 设计要点：
/// - `diaries.book_id` / `diary_versions.book_id`：预留多账本/隐私空间，
///   默认 'default'（PRD 数据层可扩展性要求）。
/// - `extra_data`：TEXT/JSON 低成本扩展位（录音路径、经纬度、AI 评分等）。
/// - 时间戳统一 INTEGER 毫秒（UTC），空值用 NULL。
const List<String> kBaseSchemaScript = [
  '''
  CREATE TABLE diaries (
    id              TEXT PRIMARY KEY,
    book_id         TEXT NOT NULL DEFAULT 'default',
    title           TEXT NOT NULL DEFAULT '',
    delta_json      TEXT NOT NULL,
    plain_text      TEXT NOT NULL DEFAULT '',
    summary         TEXT NOT NULL DEFAULT '',
    weather         TEXT,
    mood            TEXT,
    paper_theme_id  TEXT NOT NULL DEFAULT 'soft_paper',
    word_count      INTEGER NOT NULL DEFAULT 0,
    is_favorite     INTEGER NOT NULL DEFAULT 0,
    deleted_at      INTEGER,
    created_at      INTEGER NOT NULL,
    updated_at      INTEGER NOT NULL,
    extra_data      TEXT NOT NULL DEFAULT '{}'
  )
  ''',
  // 组合查询高性能索引：账本 + 软删 + 时间倒序 的首页流覆盖索引
  'CREATE INDEX idx_diaries_book_time ON diaries (book_id, deleted_at, updated_at DESC)',
  // 全文检索前缀索引（LIKE 'kw%' 与 LIKE '%kw%' 的 middle-ground 优化）
  'CREATE INDEX idx_diaries_plain_text ON diaries (plain_text)',
  '''
  CREATE TABLE diary_versions (
    id           TEXT PRIMARY KEY,
    diary_id     TEXT NOT NULL,
    book_id      TEXT NOT NULL DEFAULT 'default',
    delta_json   TEXT NOT NULL,
    plain_text   TEXT NOT NULL DEFAULT '',
    word_count   INTEGER NOT NULL DEFAULT 0,
    extra_data   TEXT NOT NULL DEFAULT '{}',
    created_at   INTEGER NOT NULL,
    FOREIGN KEY (diary_id) REFERENCES diaries(id) ON DELETE CASCADE
  )
  ''',
  'CREATE INDEX idx_versions_diary ON diary_versions (diary_id, created_at DESC)',
  '''
  CREATE TABLE tags (
    id          TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    parent_id   TEXT,
    color_hex   TEXT,
    sort_order  INTEGER NOT NULL DEFAULT 0,
    created_at  INTEGER NOT NULL,
    FOREIGN KEY (parent_id) REFERENCES tags(id) ON DELETE SET NULL
  )
  ''',
  'CREATE INDEX idx_tags_parent ON tags (parent_id, sort_order)',
  '''
  CREATE TABLE diary_tags (
    diary_id  TEXT NOT NULL,
    tag_id    TEXT NOT NULL,
    PRIMARY KEY (diary_id, tag_id),
    FOREIGN KEY (diary_id) REFERENCES diaries(id) ON DELETE CASCADE,
    FOREIGN KEY (tag_id) REFERENCES tags(id) ON DELETE CASCADE
  )
  ''',
  'CREATE INDEX idx_diary_tags_tag ON diary_tags (tag_id)',
];

/// 增量迁移映射：`目标版本 → 升级脚本`。
///
/// 示例（v2 为标签加颜色；v3 给 diaries 增加置顶字段）——
/// 发布 v1 时此表为空，仅作机制演示与扩展入口。
const Map<int, List<String>> kMigrations = <int, List<String>>{
  // 2: [
  //   'ALTER TABLE tags ADD COLUMN icon TEXT',
  //   'CREATE INDEX idx_diaries_word_count ON diaries (word_count)',
  // ],
  // 3: [
  //   'ALTER TABLE diaries ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0',
  // ],
};
