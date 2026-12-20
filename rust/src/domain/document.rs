use rusqlite::Connection;

use crate::common::error::{AppError, AppResult};
use crate::domain::tag::TagUsage;
use crate::repository as repo;

#[derive(Debug, Clone)]
pub struct Document {
    pub id: String,
    pub wid: i64,
    pub title: Option<String>,
    pub emoji: Option<String>,
    pub kind: i32,
    pub is_favorite: bool,
    pub is_lock: bool,
    pub is_delete: bool,
    pub deleted_at: Option<String>,
    pub created_at: String,
    pub updated_at: Option<String>,
}

#[derive(Debug, Clone)]
pub struct DocumentPage {
    pub items: Vec<Document>,
    pub total: i64,
}

#[derive(Debug, Clone)]
pub struct DocumentFilter {
    pub kind: i32,
    pub anomaly: i32,
    pub title_keyword: Option<String>,
    pub tag_id: Option<i64>,
    pub favorite: i32,
    pub lock: i32,
    pub created_after: Option<String>,
    pub created_before: Option<String>,
    pub updated_after: Option<String>,
    pub updated_before: Option<String>,
}

impl Default for DocumentFilter {
    fn default() -> Self {
        Self {
            kind: -1,
            anomaly: -1,
            favorite: -1,
            lock: -1,
            title_keyword: None,
            tag_id: None,
            created_after: None,
            created_before: None,
            updated_after: None,
            updated_before: None,
        }
    }
}

#[derive(Debug, Clone)]
pub struct DocumentContent {
    pub doc_id: String,
    pub content: Option<String>,
    pub plain_text: Option<String>,
}

#[derive(Debug, Clone)]
pub struct DocumentVersion {
    pub id: i64,
    pub doc_id: String,
    pub plain_text: Option<String>,
    pub pinned: bool,
    pub created_at: String,
}

#[derive(Debug, Clone)]
pub struct DocumentVersionContent {
    pub content: String,
}

#[derive(Debug, Clone)]
pub struct DocumentOverview {
    pub total: i64,
    pub recent_total: i64,
    pub favorite_total: i64,
    pub trash_total: i64,
    pub recent_documents: Vec<Document>,
    pub top_tags: Vec<TagUsage>,
}

pub const MAX_AUTO_VERSIONS: usize = 50;
pub const MAX_PINNED_VERSIONS: i64 = 20;

pub const KIND_DOCUMENT: i32 = 0;
pub const KIND_JOURNAL: i32 = 1;

pub fn create(
    conn: &mut Connection,
    wid: Option<i64>,
    title: Option<String>,
    emoji: Option<String>,
    content: Option<String>,
) -> AppResult<Document> {
    create_with_kind(conn, wid, title, emoji, content, KIND_DOCUMENT)
}

pub fn create_with_kind(
    conn: &mut Connection,
    wid: Option<i64>,
    title: Option<String>,
    emoji: Option<String>,
    content: Option<String>,
    kind: i32,
) -> AppResult<Document> {
    let wid = repo::workspace::resolve_wid(conn, wid)?;

    let tx = conn.transaction()?;
    let id = repo::document::insert(&tx, wid, title.as_deref(), emoji.as_deref(), kind)?;
    tx.execute(
        "INSERT INTO note_documents_ext (doc_id, content, plain_text, created_at, updated_at)
         VALUES (?1, ?2, NULL, ?3, NULL)",
        rusqlite::params![id, content, crate::common::now()],
    )?;
    tx.commit()?;

    repo::document::get(conn, &id)
}

pub fn journals(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Document>> {
    repo::document::journals(conn, wid)
}

pub fn create_journal(conn: &mut Connection, wid: Option<i64>, date: &str) -> AppResult<Document> {
    if chrono::NaiveDate::parse_from_str(date, "%Y-%m-%d").is_err() {
        return Err(AppError::invalid(format!(
            "日记日期格式无效，应为 yyyy-MM-dd：{date}"
        )));
    }
    let wid = repo::workspace::resolve_wid(conn, wid)?;

    if let Some(existing) = repo::document::find_journal_by_title(conn, wid, date)? {
        return Ok(existing);
    }

    create_with_kind(
        conn,
        Some(wid),
        Some(date.to_string()),
        None,
        None,
        KIND_JOURNAL,
    )
}

pub fn set_title(conn: &Connection, id: &str, title: Option<String>) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::set_title(conn, id, title.as_deref())
}

pub fn set_emoji(conn: &Connection, id: &str, emoji: Option<String>) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::set_emoji(conn, id, emoji.as_deref())
}

pub fn set_favorite(conn: &Connection, id: &str, favorite: bool) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::set_favorite(conn, id, favorite)
}

pub fn set_lock(conn: &Connection, id: &str, lock: bool) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::set_lock(conn, id, lock)
}

pub fn set_content(
    conn: &Connection,
    id: &str,
    content: &str,
    plain_text: Option<&str>,
) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::set_content(conn, id, content, plain_text)
}

pub fn move_to_trash(conn: &Connection, id: &str) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::move_to_trash(conn, id)
}

pub fn restore(conn: &Connection, id: &str) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::document::restore(conn, id)
}

pub fn delete(conn: &Connection, id: &str) -> AppResult<()> {
    ensure_exists(conn, id)?;
    let ids = [id.to_string()];
    repo::document::delete_many_cascade(conn, &ids)
}

pub fn get_content(conn: &Connection, id: &str) -> AppResult<DocumentContent> {
    if repo::document::find(conn, id)?.is_none() {
        return Err(AppError::not_found(format!("文档 {id} 不存在")));
    }
    Ok(
        repo::document::content(conn, id)?.unwrap_or(DocumentContent {
            doc_id: id.to_string(),
            content: None,
            plain_text: None,
        }),
    )
}

fn ensure_exists(conn: &Connection, id: &str) -> AppResult<()> {
    if repo::document::find(conn, id)?.is_none() {
        return Err(AppError::not_found(format!("文档 {id} 不存在")));
    }
    Ok(())
}
