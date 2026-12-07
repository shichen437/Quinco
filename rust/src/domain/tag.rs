use rusqlite::Connection;
use rusqlite::OptionalExtension;

use crate::common::error::{AppError, AppResult};
use crate::repository as repo;

pub const DEFAULT_TAG_COLOR: &str = "#9CA3AF";

#[derive(Debug, Clone)]
pub struct Tag {
    pub id: i64,
    pub wid: i64,
    pub name: String,
    pub color: String,
    pub created_at: String,
    pub updated_at: Option<String>,
}

#[derive(Debug, Clone)]
pub struct TagUsage {
    pub id: i64,
    pub wid: i64,
    pub name: String,
    pub color: String,
    pub created_at: String,
    pub updated_at: Option<String>,
    pub doc_count: i64,
}

pub fn create(
    conn: &mut Connection,
    wid: Option<i64>,
    name: &str,
    color: Option<String>,
) -> AppResult<Tag> {
    let wid = repo::workspace::resolve_wid(conn, wid)?;
    let name = name.trim();
    if name.is_empty() {
        return Err(AppError::invalid("标签名称不能为空"));
    }
    if repo::tag::name_exists(conn, wid, name)? {
        return Err(AppError::already_exists(format!("标签「{name}」已存在")));
    }

    let color = color.unwrap_or_else(|| DEFAULT_TAG_COLOR.to_string());
    let id = repo::tag::insert(conn, wid, name, &color)?;
    repo::tag::get(conn, id)
}

pub fn update(
    conn: &Connection,
    id: i64,
    name: Option<String>,
    color: Option<String>,
) -> AppResult<()> {
    if repo::tag::find(conn, id)?.is_none() {
        return Err(AppError::not_found(format!("标签 {id} 不存在")));
    }

    if let Some(name) = name {
        let name = name.trim();
        if name.is_empty() {
            return Err(AppError::invalid("标签名称不能为空"));
        }
        if repo::tag::name_exists_excluding(conn, name, id)? {
            return Err(AppError::already_exists(format!("标签「{name}」已存在")));
        }
        repo::tag::set_name(conn, id, name)?;
    }
    if let Some(color) = color {
        repo::tag::set_color(conn, id, &color)?;
    }
    Ok(())
}

pub fn delete(conn: &Connection, id: i64) -> AppResult<()> {
    if repo::tag::find(conn, id)?.is_none() {
        return Err(AppError::not_found(format!("标签 {id} 不存在")));
    }
    repo::tag::delete(conn, id)
}

pub fn add_to_document(
    conn: &mut Connection,
    doc_id: &str,
    name: &str,
    color: Option<String>,
) -> AppResult<Tag> {
    let doc = repo::document::get(conn, doc_id)?;
    let name = name.trim();
    if name.is_empty() {
        return Err(AppError::invalid("标签名称不能为空"));
    }

    let tx = conn.transaction()?;
    let tag = match repo::tag::find_by_name(&tx, doc.wid, name)? {
        Some(tag) => tag,
        None => {
            let color = color.unwrap_or_else(|| DEFAULT_TAG_COLOR.to_string());
            let id = repo::tag::insert(&tx, doc.wid, name, &color)?;
            repo::tag::get(&tx, id)?
        }
    };

    let linked = tx
        .query_row(
            "SELECT 1 FROM note_tags_link WHERE doc_id = ?1 AND tag_id = ?2",
            rusqlite::params![doc_id, tag.id],
            |_| Ok(true),
        )
        .optional()?
        .unwrap_or(false);
    if !linked {
        tx.execute(
            "INSERT INTO note_tags_link (doc_id, tag_id, created_at, updated_at)
             VALUES (?1, ?2, ?3, NULL)",
            rusqlite::params![doc_id, tag.id, crate::common::now()],
        )?;
    }
    tx.commit()?;

    Ok(tag)
}

pub fn remove_from_document(conn: &Connection, doc_id: &str, tag_id: i64) -> AppResult<()> {
    if repo::document::find(conn, doc_id)?.is_none() {
        return Err(AppError::not_found(format!("文档 {doc_id} 不存在")));
    }
    repo::document::remove_tag_link(conn, doc_id, tag_id)
}
