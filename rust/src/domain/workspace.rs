use rusqlite::Connection;
use rusqlite::OptionalExtension;

use crate::common::error::{AppError, AppResult};
use crate::common::now;
use crate::repository as repo;

#[derive(Debug, Clone)]
pub struct Workspace {
    pub id: i64,
    pub name: String,
    pub emoji: Option<String>,
    pub color: Option<String>,
    pub is_current: bool,
    pub kind: i32,
    pub created_at: String,
    pub updated_at: Option<String>,
}

pub fn create(conn: &mut Connection, name: &str) -> AppResult<Workspace> {
    let name = name.trim();
    if name.is_empty() {
        return Err(AppError::invalid("工作空间名称不能为空"));
    }
    if repo::workspace::name_exists(conn, name)? {
        return Err(AppError::already_exists(format!(
            "工作空间「{name}」已存在"
        )));
    }

    let is_current = repo::workspace::current_id(conn)?.is_none();
    let id = repo::workspace::insert(conn, name, is_current)?;
    repo::workspace::get(conn, id)
}

pub fn rename(conn: &Connection, id: i64, name: &str) -> AppResult<()> {
    let name = name.trim();
    if name.is_empty() {
        return Err(AppError::invalid("工作空间名称不能为空"));
    }
    ensure_exists(conn, id)?;
    if repo::workspace::name_exists_excluding(conn, name, id)? {
        return Err(AppError::already_exists(format!(
            "工作空间「{name}」已存在"
        )));
    }
    repo::workspace::set_name(conn, id, name)
}

pub fn set_color(conn: &Connection, id: i64, color: Option<String>) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::workspace::set_color(conn, id, color.as_deref())
}

pub fn set_emoji(conn: &Connection, id: i64, emoji: Option<String>) -> AppResult<()> {
    ensure_exists(conn, id)?;
    repo::workspace::set_emoji(conn, id, emoji.as_deref())
}

pub fn switch(conn: &mut Connection, id: i64) -> AppResult<()> {
    ensure_exists(conn, id)?;

    let tx = conn.transaction()?;
    tx.execute(
        "UPDATE sys_workspace SET is_current = 0 WHERE is_current = 1",
        [],
    )?;
    tx.execute(
        "UPDATE sys_workspace SET is_current = 1, updated_at = ?1 WHERE id = ?2",
        rusqlite::params![now(), id],
    )?;
    tx.commit()?;
    Ok(())
}

pub fn delete(conn: &mut Connection, id: i64) -> AppResult<()> {
    let tx = conn.transaction()?;
    let is_current = tx
        .query_row(
            "SELECT is_current FROM sys_workspace WHERE id = ?1",
            [id],
            |row| row.get::<_, bool>(0),
        )
        .optional()?
        .ok_or_else(|| AppError::not_found(format!("工作空间 {id} 不存在")))?;

    let doc_ids = repo::document::ids_by_wid(&tx, id)?;
    repo::document::delete_many_cascade(&tx, &doc_ids)?;
    tx.execute(
        "DELETE FROM note_tags_link WHERE tag_id IN (SELECT id FROM note_tags WHERE wid = ?1)",
        [id],
    )?;
    tx.execute("DELETE FROM note_tags WHERE wid = ?1", [id])?;
    tx.execute("DELETE FROM sys_workspace WHERE id = ?1", [id])?;

    if is_current {
        let next = tx
            .query_row(
                "SELECT id FROM sys_workspace ORDER BY id LIMIT 1",
                [],
                |row| row.get::<_, i64>(0),
            )
            .optional()?;
        if let Some(next) = next {
            tx.execute(
                "UPDATE sys_workspace SET is_current = 1, updated_at = ?1 WHERE id = ?2",
                rusqlite::params![now(), next],
            )?;
        }
    }

    tx.commit()?;
    Ok(())
}

pub fn reset(conn: &mut Connection, id: i64) -> AppResult<()> {
    let tx = conn.transaction()?;
    let _: i64 = tx
        .query_row("SELECT id FROM sys_workspace WHERE id = ?1", [id], |row| {
            row.get(0)
        })
        .optional()?
        .ok_or_else(|| AppError::not_found(format!("工作空间 {id} 不存在")))?;

    let doc_ids = repo::document::ids_by_wid(&tx, id)?;
    repo::document::delete_many_cascade(&tx, &doc_ids)?;
    tx.execute(
        "DELETE FROM note_tags_link WHERE tag_id IN (SELECT id FROM note_tags WHERE wid = ?1)",
        [id],
    )?;
    tx.execute("DELETE FROM note_tags WHERE wid = ?1", [id])?;
    tx.execute(
        "UPDATE sys_workspace SET updated_at = ?1 WHERE id = ?2",
        rusqlite::params![now(), id],
    )?;
    tx.commit()?;
    Ok(())
}

fn ensure_exists(conn: &Connection, id: i64) -> AppResult<()> {
    if repo::workspace::find(conn, id)?.is_none() {
        return Err(AppError::not_found(format!("工作空间 {id} 不存在")));
    }
    Ok(())
}
