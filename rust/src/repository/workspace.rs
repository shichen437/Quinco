use rusqlite::{Connection, OptionalExtension, Row};

use crate::common::error::{AppError, AppResult};
use crate::common::now;
use crate::domain::workspace::Workspace;

const COLUMNS: &str = "id, name, emoji, color, is_current, type, created_at, updated_at";

fn map_row(row: &Row<'_>) -> rusqlite::Result<Workspace> {
    Ok(Workspace {
        id: row.get(0)?,
        name: row.get(1)?,
        emoji: row.get(2)?,
        color: row.get(3)?,
        is_current: row.get(4)?,
        kind: row.get(5)?,
        created_at: row.get(6)?,
        updated_at: row.get(7)?,
    })
}

pub fn list(conn: &Connection) -> AppResult<Vec<Workspace>> {
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM sys_workspace ORDER BY is_current DESC, id ASC"
    ))?;
    let rows = stmt.query_map([], map_row)?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn find(conn: &Connection, id: i64) -> AppResult<Option<Workspace>> {
    conn.query_row(
        &format!("SELECT {COLUMNS} FROM sys_workspace WHERE id = ?1"),
        [id],
        map_row,
    )
    .optional()
    .map_err(Into::into)
}

pub fn get(conn: &Connection, id: i64) -> AppResult<Workspace> {
    find(conn, id)?.ok_or_else(|| AppError::not_found(format!("工作空间 {id} 不存在")))
}

pub fn insert(conn: &Connection, name: &str, is_current: bool) -> AppResult<i64> {
    conn.execute(
        "INSERT INTO sys_workspace (name, is_current, type, created_at) VALUES (?1, ?2, 0, ?3)",
        rusqlite::params![name, is_current, now()],
    )?;
    Ok(conn.last_insert_rowid())
}

pub fn name_exists(conn: &Connection, name: &str) -> AppResult<bool> {
    let count: i64 = conn.query_row(
        "SELECT COUNT(*) FROM sys_workspace WHERE name = ?1",
        [name],
        |row| row.get(0),
    )?;
    Ok(count > 0)
}

pub fn name_exists_excluding(conn: &Connection, name: &str, id: i64) -> AppResult<bool> {
    let count: i64 = conn.query_row(
        "SELECT COUNT(*) FROM sys_workspace WHERE name = ?1 AND id <> ?2",
        rusqlite::params![name, id],
        |row| row.get(0),
    )?;
    Ok(count > 0)
}

pub fn current_id(conn: &Connection) -> AppResult<Option<i64>> {
    conn.query_row(
        "SELECT id FROM sys_workspace WHERE is_current = 1 ORDER BY id LIMIT 1",
        [],
        |row| row.get(0),
    )
    .optional()
    .map_err(Into::into)
}

pub fn resolve_wid(conn: &Connection, wid: Option<i64>) -> AppResult<i64> {
    match wid {
        Some(id) => {
            if find(conn, id)?.is_none() {
                return Err(AppError::not_found(format!("工作空间 {id} 不存在")));
            }
            Ok(id)
        }
        None => current_id(conn)?.ok_or_else(AppError::no_current_workspace),
    }
}

pub fn set_name(conn: &Connection, id: i64, name: &str) -> AppResult<()> {
    conn.execute(
        "UPDATE sys_workspace SET name = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![name, now(), id],
    )?;
    Ok(())
}

pub fn set_color(conn: &Connection, id: i64, color: Option<&str>) -> AppResult<()> {
    conn.execute(
        "UPDATE sys_workspace SET color = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![color, now(), id],
    )?;
    Ok(())
}

pub fn set_emoji(conn: &Connection, id: i64, emoji: Option<&str>) -> AppResult<()> {
    conn.execute(
        "UPDATE sys_workspace SET emoji = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![emoji, now(), id],
    )?;
    Ok(())
}
