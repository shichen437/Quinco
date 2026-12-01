use rusqlite::{Connection, OptionalExtension, Row};

use crate::common::error::{AppError, AppResult};
use crate::common::now;
use crate::domain::document::Document;
use crate::domain::tag::Tag;
use crate::repository::workspace::resolve_wid;

const COLUMNS: &str = "id, wid, name, color, created_at, updated_at";

fn map_row(row: &Row<'_>) -> rusqlite::Result<Tag> {
    Ok(Tag {
        id: row.get(0)?,
        wid: row.get(1)?,
        name: row.get(2)?,
        color: row.get(3)?,
        created_at: row.get(4)?,
        updated_at: row.get(5)?,
    })
}

fn map_document_row(row: &Row<'_>) -> rusqlite::Result<Document> {
    Ok(Document {
        id: row.get(0)?,
        wid: row.get(1)?,
        title: row.get(2)?,
        emoji: row.get(3)?,
        kind: row.get(4)?,
        is_favorite: row.get(5)?,
        is_lock: row.get(6)?,
        is_delete: row.get(7)?,
        deleted_at: row.get(8)?,
        created_at: row.get(9)?,
        updated_at: row.get(10)?,
    })
}

pub fn list(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Tag>> {
    let wid = resolve_wid(conn, wid)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_tags WHERE wid = ?1 ORDER BY id ASC"
    ))?;
    let rows = stmt.query_map([wid], map_row)?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn find(conn: &Connection, id: i64) -> AppResult<Option<Tag>> {
    conn.query_row(
        &format!("SELECT {COLUMNS} FROM note_tags WHERE id = ?1"),
        [id],
        map_row,
    )
    .optional()
    .map_err(Into::into)
}

pub fn get(conn: &Connection, id: i64) -> AppResult<Tag> {
    find(conn, id)?.ok_or_else(|| AppError::not_found(format!("标签 {id} 不存在")))
}

pub fn find_by_name(conn: &Connection, wid: i64, name: &str) -> AppResult<Option<Tag>> {
    conn.query_row(
        &format!("SELECT {COLUMNS} FROM note_tags WHERE wid = ?1 AND name = ?2 LIMIT 1"),
        rusqlite::params![wid, name],
        map_row,
    )
    .optional()
    .map_err(Into::into)
}

pub fn name_exists(conn: &Connection, wid: i64, name: &str) -> AppResult<bool> {
    let count: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_tags WHERE wid = ?1 AND name = ?2",
        rusqlite::params![wid, name],
        |row| row.get(0),
    )?;
    Ok(count > 0)
}

pub fn name_exists_excluding(conn: &Connection, name: &str, id: i64) -> AppResult<bool> {
    let tag = get(conn, id)?;
    let count: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_tags WHERE wid = ?1 AND name = ?2 AND id <> ?3",
        rusqlite::params![tag.wid, name, id],
        |row| row.get(0),
    )?;
    Ok(count > 0)
}

pub fn insert(conn: &Connection, wid: i64, name: &str, color: &str) -> AppResult<i64> {
    conn.execute(
        "INSERT INTO note_tags (wid, name, color, created_at) VALUES (?1, ?2, ?3, ?4)",
        rusqlite::params![wid, name, color, now()],
    )?;
    Ok(conn.last_insert_rowid())
}

pub fn set_name(conn: &Connection, id: i64, name: &str) -> AppResult<()> {
    conn.execute(
        "UPDATE note_tags SET name = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![name, now(), id],
    )?;
    Ok(())
}

pub fn set_color(conn: &Connection, id: i64, color: &str) -> AppResult<()> {
    conn.execute(
        "UPDATE note_tags SET color = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![color, now(), id],
    )?;
    Ok(())
}

pub fn delete(conn: &Connection, id: i64) -> AppResult<()> {
    conn.execute("DELETE FROM note_tags_link WHERE tag_id = ?1", [id])?;
    conn.execute("DELETE FROM note_tags WHERE id = ?1", [id])?;
    Ok(())
}

pub fn documents(conn: &Connection, tag_id: i64) -> AppResult<Vec<Document>> {
    let tag = get(conn, tag_id)?;
    let mut stmt = conn.prepare(
        "SELECT d.id, d.wid, d.title, d.emoji, d.type, d.is_favorite, d.is_lock,
                d.is_delete, d.deleted_at, d.created_at, d.updated_at
         FROM note_documents d
         JOIN note_tags_link l ON l.doc_id = d.id
         WHERE l.tag_id = ?1 AND d.is_delete = 0 AND d.wid = ?2
         ORDER BY COALESCE(d.updated_at, d.created_at) DESC, d.id DESC",
    )?;
    let rows = stmt.query_map(rusqlite::params![tag_id, tag.wid], map_document_row)?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}
