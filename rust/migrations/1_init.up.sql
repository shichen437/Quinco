CREATE TABLE IF NOT EXISTS sys_workspace(
    id INTEGER PRIMARY KEY AUTOINCREMENT,  -- ID
    name varchar(255) NOT NULL unique, -- 工作空间名称
    emoji varchar(255), -- emoji
    color varchar(255), -- 主题颜色
    is_current tinyint(1) DEFAULT 0, -- 是否选中
    type tinyint(2) DEFAULT 0, -- 类型
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

-- 只在完全没有工作空间时播种示例数据，保证本迁移可重复执行
-- （旧库由早期的 `_quinco_migrations` 机制创建，`schema_migrations` 为空，
-- 启动时会重放本迁移，若用裸 INSERT 会触发 name 的 UNIQUE 约束）。
INSERT INTO sys_workspace (name, is_current, type, created_at)
SELECT 'Demo workspace', 1, 1, DATETIME('now', 'localtime')
WHERE NOT EXISTS (SELECT 1 FROM sys_workspace);


CREATE TABLE IF NOT EXISTS note_documents(
    id text PRIMARY KEY,  -- ID
    wid INTEGER NOT NULL, -- 工作空间 id
    title text, -- 标题
    emoji text, -- 表情
    type tinyint(2) DEFAULT 0, -- 文档类型
    is_favorite tinyint(1) DEFAULT 0,
    is_lock tinyint(1) DEFAULT 0,
    is_delete tinyint(1) DEFAULT 0,
    deleted_at datetime(0) DEFAULT NULL,
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

CREATE INDEX IF NOT EXISTS idx_documents_type ON note_documents (
    wid, type
);

CREATE TABLE IF NOT EXISTS note_documents_ext(
    id INTEGER PRIMARY KEY AUTOINCREMENT,  -- ID
    doc_id text NOT NULL,
    content text,
    plain_text text,
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_documents_ext_did ON note_documents_ext (
    doc_id
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_documents_ext_updatedAt ON note_documents_ext (
    updated_at
);

CREATE TABLE IF NOT EXISTS note_documents_link(
    id INTEGER PRIMARY KEY AUTOINCREMENT,  -- ID
    source_doc_id text NOT NULL,
    target_doc_id text,
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

CREATE INDEX IF NOT EXISTS idx_documents_link_source ON note_documents_link (
    source_doc_id
);

CREATE INDEX IF NOT EXISTS idx_documents_link_target ON note_documents_link (
    target_doc_id
);

CREATE TABLE IF NOT EXISTS note_tags(
    id INTEGER PRIMARY KEY AUTOINCREMENT,  -- ID
    wid INTEGER NOT NULL, -- 工作空间 id
    name text NOT NULL, -- 标签名称
    color text NOT NULL, -- 标签颜色
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

CREATE INDEX IF NOT EXISTS idx_tags_wid ON note_tags (
    wid
);

CREATE TABLE IF NOT EXISTS note_tags_link(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    doc_id text NOT NULL,
    tag_id INTEGER NOT NULL,
    created_at datetime(0) NOT NULL, -- Created Time
    updated_at datetime(0) DEFAULT NULL -- Updated Time
);

CREATE INDEX IF NOT EXISTS idx_tags_link_doc_id ON note_tags_link (
    doc_id
);

CREATE INDEX IF NOT EXISTS idx_tags_link_tag_id ON note_tags_link (
    tag_id
);

CREATE TABLE IF NOT EXISTS note_document_versions(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    doc_id text NOT NULL,
    content text NOT NULL,
    plain_text text,
    pinned tinyint(2) DEFAULT 0,
    created_at datetime(0) NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_note_document_versions_doc
    ON note_document_versions (doc_id, id DESC);
