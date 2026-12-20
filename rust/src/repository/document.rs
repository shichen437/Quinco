use std::collections::HashSet;

use rusqlite::{params_from_iter, types::Value, Connection, MappedRows, OptionalExtension, Row};

use crate::common::error::AppResult;
use crate::common::now;
use crate::domain::document::{
    Document, DocumentContent, DocumentFilter, DocumentOverview, DocumentPage,
};
use crate::domain::graph::{GraphData, GraphEdge, GraphNode};
use crate::domain::space_checkup::SpaceCheckupStats;
use crate::domain::tag::{Tag, TagUsage};
use crate::repository::workspace::resolve_wid;

const COLUMNS: &str =
    "id, wid, title, emoji, type, is_favorite, is_lock, is_delete, deleted_at, created_at, updated_at";
const COLUMNS_PREFIXED: &str = "d.id, d.wid, d.title, d.emoji, d.type, d.is_favorite, d.is_lock, \
     d.is_delete, d.deleted_at, d.created_at, d.updated_at";
fn map_row(row: &Row<'_>) -> rusqlite::Result<Document> {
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

fn map_tag_row(row: &Row<'_>) -> rusqlite::Result<Tag> {
    Ok(Tag {
        id: row.get(0)?,
        wid: row.get(1)?,
        name: row.get(2)?,
        color: row.get(3)?,
        created_at: row.get(4)?,
        updated_at: row.get(5)?,
    })
}

fn collect_documents<F>(rows: MappedRows<'_, F>) -> AppResult<Vec<Document>>
where
    F: FnMut(&Row<'_>) -> rusqlite::Result<Document>,
{
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

const KIND_DOCUMENT: i32 = 0;
const KIND_JOURNAL: i32 = 1;

pub fn list(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Document>> {
    let wid = resolve_wid(conn, wid)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 0
         ORDER BY COALESCE(updated_at, created_at) DESC, id DESC"
    ))?;
    let rows = stmt.query_map([wid], map_row)?;
    collect_documents(rows)
}

fn count_by_deleted(conn: &Connection, wid: i64, is_delete: bool) -> AppResult<i64> {
    let flag = if is_delete { 1 } else { 0 };
    let count: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_documents WHERE wid = ?1 AND is_delete = ?2",
        rusqlite::params![wid, flag],
        |row| row.get(0),
    )?;
    Ok(count)
}

pub fn list_page(
    conn: &Connection,
    wid: Option<i64>,
    offset: i64,
    limit: i64,
) -> AppResult<DocumentPage> {
    let wid = resolve_wid(conn, wid)?;
    let total = count_by_deleted(conn, wid, false)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 0
         ORDER BY COALESCE(updated_at, created_at) DESC, id DESC
         LIMIT ?2 OFFSET ?3"
    ))?;
    let rows = stmt.query_map(rusqlite::params![wid, limit, offset], map_row)?;
    Ok(DocumentPage {
        items: collect_documents(rows)?,
        total,
    })
}

fn build_document_filter(filter: &DocumentFilter) -> (String, Vec<Value>) {
    let mut sql = String::new();
    let mut params: Vec<Value> = Vec::new();

    fn push(sql: &mut String, params: &mut Vec<Value>, condition: &str, value: Value) {
        let index = params.len() + 2;
        sql.push_str(" AND ");
        sql.push_str(&condition.replace("{p}", &index.to_string()));
        params.push(value);
    }

    if filter.kind >= 0 {
        push(
            &mut sql,
            &mut params,
            "d.type = ?{p}",
            Value::Integer(i64::from(filter.kind)),
        );
    }
    match filter.anomaly {
        0 => sql.push_str(" AND TRIM(COALESCE(d.title, '')) = ''"),
        1 => sql.push_str(
            " AND NOT EXISTS (SELECT 1 FROM note_documents_ext e \
             WHERE e.doc_id = d.id AND TRIM(COALESCE(e.plain_text, '')) <> '')",
        ),
        _ => {}
    }
    if let Some(keyword) = filter.title_keyword.as_deref().map(str::trim) {
        if !keyword.is_empty() {
            push(
                &mut sql,
                &mut params,
                "d.title LIKE ?{p}",
                Value::Text(format!("%{keyword}%")),
            );
        }
    }
    if let Some(tag_id) = filter.tag_id {
        push(
            &mut sql,
            &mut params,
            "EXISTS (SELECT 1 FROM note_tags_link l \
             WHERE l.doc_id = d.id AND l.tag_id = ?{p})",
            Value::Integer(tag_id),
        );
    }
    if filter.favorite >= 0 {
        push(
            &mut sql,
            &mut params,
            "d.is_favorite = ?{p}",
            Value::Integer(i64::from(filter.favorite)),
        );
    }
    if filter.lock >= 0 {
        push(
            &mut sql,
            &mut params,
            "d.is_lock = ?{p}",
            Value::Integer(i64::from(filter.lock)),
        );
    }
    for (value, condition) in [
        (&filter.created_after, "d.created_at >= ?{p}"),
        (&filter.created_before, "d.created_at <= ?{p}"),
        (&filter.updated_after, "d.updated_at >= ?{p}"),
        (&filter.updated_before, "d.updated_at <= ?{p}"),
    ] {
        if let Some(bound) = value.as_deref() {
            if !bound.is_empty() {
                push(
                    &mut sql,
                    &mut params,
                    condition,
                    Value::Text(bound.to_string()),
                );
            }
        }
    }

    (sql, params)
}

pub fn filter_page(
    conn: &Connection,
    wid: Option<i64>,
    filter: &DocumentFilter,
    offset: i64,
    limit: i64,
) -> AppResult<DocumentPage> {
    let wid = resolve_wid(conn, wid)?;
    let (clause, mut filter_params) = build_document_filter(filter);
    let mut params = Vec::with_capacity(filter_params.len() + 3);
    params.push(Value::Integer(wid));
    params.append(&mut filter_params);
    let base = format!("FROM note_documents d WHERE d.wid = ?1 AND d.is_delete = 0{clause}");

    let total: i64 = conn.query_row(
        &format!("SELECT COUNT(*) {base}"),
        params_from_iter(params.iter()),
        |row| row.get(0),
    )?;

    let limit_index = params.len() + 1;
    let offset_index = params.len() + 2;
    params.push(Value::Integer(limit));
    params.push(Value::Integer(offset));

    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS_PREFIXED} {base}
         ORDER BY COALESCE(d.updated_at, d.created_at) DESC, d.id DESC
         LIMIT ?{limit_index} OFFSET ?{offset_index}"
    ))?;
    let rows = stmt.query_map(params_from_iter(params.iter()), map_row)?;
    Ok(DocumentPage {
        items: collect_documents(rows)?,
        total,
    })
}

pub fn favorites(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Document>> {
    let wid = resolve_wid(conn, wid)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 0 AND is_favorite = 1
         ORDER BY COALESCE(updated_at, created_at) DESC, id DESC"
    ))?;
    let rows = stmt.query_map([wid], map_row)?;
    collect_documents(rows)
}

pub fn journals(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Document>> {
    let wid = resolve_wid(conn, wid)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 0 AND type = {KIND_JOURNAL}
         ORDER BY title ASC, id ASC"
    ))?;
    let rows = stmt.query_map([wid], map_row)?;
    collect_documents(rows)
}

pub fn find_journal_by_title(
    conn: &Connection,
    wid: i64,
    title: &str,
) -> AppResult<Option<Document>> {
    conn.query_row(
        &format!(
            "SELECT {COLUMNS} FROM note_documents
             WHERE wid = ?1 AND type = {KIND_JOURNAL} AND title = ?2 AND is_delete = 0
             LIMIT 1"
        ),
        rusqlite::params![wid, title],
        map_row,
    )
    .optional()
    .map_err(Into::into)
}

pub fn trash(conn: &Connection, wid: Option<i64>) -> AppResult<Vec<Document>> {
    let wid = resolve_wid(conn, wid)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 1
         ORDER BY deleted_at DESC, id DESC"
    ))?;
    let rows = stmt.query_map([wid], map_row)?;
    collect_documents(rows)
}

pub fn trash_page(
    conn: &Connection,
    wid: Option<i64>,
    offset: i64,
    limit: i64,
) -> AppResult<DocumentPage> {
    let wid = resolve_wid(conn, wid)?;
    let total = count_by_deleted(conn, wid, true)?;
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 1
         ORDER BY deleted_at DESC, id DESC
         LIMIT ?2 OFFSET ?3"
    ))?;
    let rows = stmt.query_map(rusqlite::params![wid, limit, offset], map_row)?;
    Ok(DocumentPage {
        items: collect_documents(rows)?,
        total,
    })
}

pub const OVERVIEW_RECENT_LIMIT: i64 = 7;
pub const OVERVIEW_TAG_LIMIT: i64 = 7;

pub fn overview(conn: &Connection, wid: Option<i64>) -> AppResult<DocumentOverview> {
    let wid = resolve_wid(conn, wid)?;

    let total = count_by_deleted(conn, wid, false)?;
    let trash_total = count_by_deleted(conn, wid, true)?;
    let favorite_total: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_documents
         WHERE wid = ?1 AND is_delete = 0 AND is_favorite = 1",
        [wid],
        |row| row.get(0),
    )?;
    let cutoff = (chrono::Local::now() - chrono::Duration::days(7))
        .format("%Y-%m-%d %H:%M:%S")
        .to_string();
    let recent_total: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_documents
         WHERE wid = ?1 AND is_delete = 0 AND created_at >= ?2",
        rusqlite::params![wid, cutoff],
        |row| row.get(0),
    )?;

    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS} FROM note_documents
         WHERE wid = ?1 AND is_delete = 0
         ORDER BY COALESCE(updated_at, created_at) DESC, id DESC
         LIMIT ?2"
    ))?;
    let rows = stmt.query_map(rusqlite::params![wid, OVERVIEW_RECENT_LIMIT], map_row)?;
    let recent_documents = collect_documents(rows)?;

    let mut stmt = conn.prepare(
        "SELECT t.id, t.wid, t.name, t.color, t.created_at, t.updated_at,
                COUNT(d.id) AS doc_count
         FROM note_tags t
         LEFT JOIN note_tags_link l ON l.tag_id = t.id
         LEFT JOIN note_documents d ON d.id = l.doc_id AND d.is_delete = 0
         WHERE t.wid = ?1
         GROUP BY t.id
         ORDER BY doc_count DESC, t.id ASC
         LIMIT ?2",
    )?;
    let rows = stmt.query_map(rusqlite::params![wid, OVERVIEW_TAG_LIMIT], |row| {
        Ok(TagUsage {
            id: row.get(0)?,
            wid: row.get(1)?,
            name: row.get(2)?,
            color: row.get(3)?,
            created_at: row.get(4)?,
            updated_at: row.get(5)?,
            doc_count: row.get(6)?,
        })
    })?;
    let mut top_tags = Vec::new();
    for row in rows {
        top_tags.push(row?);
    }

    Ok(DocumentOverview {
        total,
        recent_total,
        favorite_total,
        trash_total,
        recent_documents,
        top_tags,
    })
}

pub fn space_checkup(conn: &Connection, wid: Option<i64>) -> AppResult<SpaceCheckupStats> {
    let wid = resolve_wid(conn, wid)?;

    let orphan_documents: i64 = conn.query_row(
        &format!(
            "SELECT COUNT(*) FROM note_documents d
             WHERE d.wid = ?1 AND d.is_delete = 0 AND d.type = {KIND_DOCUMENT}
               AND NOT EXISTS (
                 SELECT 1 FROM note_documents_link l
                 WHERE l.source_doc_id = d.id OR l.target_doc_id = d.id
               )"
        ),
        [wid],
        |row| row.get(0),
    )?;

    let orphan_tags: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_tags t
         WHERE t.wid = ?1
           AND NOT EXISTS (SELECT 1 FROM note_tags_link l WHERE l.tag_id = t.id)",
        [wid],
        |row| row.get(0),
    )?;

    let empty_documents: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_documents d
         LEFT JOIN note_documents_ext e ON e.doc_id = d.id
         WHERE d.wid = ?1 AND d.is_delete = 0
           AND TRIM(COALESCE(e.plain_text, '')) = ''",
        [wid],
        |row| row.get(0),
    )?;

    let untitled_documents: i64 = conn.query_row(
        "SELECT COUNT(*) FROM note_documents
         WHERE wid = ?1 AND is_delete = 0
           AND TRIM(COALESCE(title, '')) = ''",
        [wid],
        |row| row.get(0),
    )?;

    Ok(SpaceCheckupStats {
        orphan_documents,
        orphan_tags,
        empty_documents,
        untitled_documents,
    })
}

pub fn find(conn: &Connection, id: &str) -> AppResult<Option<Document>> {
    conn.query_row(
        &format!("SELECT {COLUMNS} FROM note_documents WHERE id = ?1"),
        [id],
        map_row,
    )
    .optional()
    .map_err(Into::into)
}

pub fn get(conn: &Connection, id: &str) -> AppResult<Document> {
    find(conn, id)?
        .ok_or_else(|| crate::common::error::AppError::not_found(format!("文档 {id} 不存在")))
}

pub fn insert(
    conn: &Connection,
    wid: i64,
    title: Option<&str>,
    emoji: Option<&str>,
    kind: i32,
) -> AppResult<String> {
    let id = uuid::Uuid::new_v4().to_string();
    conn.execute(
        "INSERT INTO note_documents
            (id, wid, title, emoji, type, is_favorite, is_lock, is_delete, created_at)
         VALUES (?1, ?2, ?3, ?4, ?5, 0, 0, 0, ?6)",
        rusqlite::params![id, wid, title, emoji, kind, now()],
    )?;
    Ok(id)
}

pub fn set_title(conn: &Connection, id: &str, title: Option<&str>) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET title = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![title, now(), id],
    )?;
    Ok(())
}

pub fn set_emoji(conn: &Connection, id: &str, emoji: Option<&str>) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET emoji = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![emoji, now(), id],
    )?;
    Ok(())
}

pub fn set_favorite(conn: &Connection, id: &str, value: bool) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET is_favorite = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![value, now(), id],
    )?;
    Ok(())
}

pub fn set_lock(conn: &Connection, id: &str, value: bool) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET is_lock = ?1, updated_at = ?2 WHERE id = ?3",
        rusqlite::params![value, now(), id],
    )?;
    Ok(())
}

pub fn move_to_trash(conn: &Connection, id: &str) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET is_delete = 1, deleted_at = ?1, updated_at = ?1 WHERE id = ?2",
        rusqlite::params![now(), id],
    )?;
    Ok(())
}

pub fn restore(conn: &Connection, id: &str) -> AppResult<()> {
    conn.execute(
        "UPDATE note_documents SET is_delete = 0, deleted_at = NULL, updated_at = ?1 WHERE id = ?2",
        rusqlite::params![now(), id],
    )?;
    Ok(())
}

pub fn content(conn: &Connection, doc_id: &str) -> AppResult<Option<DocumentContent>> {
    conn.query_row(
        "SELECT doc_id, content, plain_text FROM note_documents_ext WHERE doc_id = ?1",
        [doc_id],
        |row| {
            Ok(DocumentContent {
                doc_id: row.get(0)?,
                content: row.get(1)?,
                plain_text: row.get(2)?,
            })
        },
    )
    .optional()
    .map_err(Into::into)
}

pub fn set_content(
    conn: &Connection,
    doc_id: &str,
    content: &str,
    plain_text: Option<&str>,
) -> AppResult<()> {
    let timestamp = now();
    let targets = parse_doc_ref_targets(content);

    let tx = conn.unchecked_transaction()?;
    tx.execute(
        "INSERT INTO note_documents_ext (doc_id, content, plain_text, created_at, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?4)
         ON CONFLICT(doc_id) DO UPDATE SET
            content = excluded.content,
            plain_text = COALESCE(excluded.plain_text, note_documents_ext.plain_text),
            updated_at = excluded.updated_at",
        rusqlite::params![doc_id, content, plain_text, timestamp],
    )?;
    tx.execute(
        "UPDATE note_documents SET updated_at = ?1 WHERE id = ?2",
        rusqlite::params![timestamp, doc_id],
    )?;
    sync_links(&tx, doc_id, &targets, &timestamp)?;
    tx.commit()?;
    Ok(())
}

fn sync_links(
    conn: &Connection,
    source_doc_id: &str,
    targets: &[String],
    timestamp: &str,
) -> AppResult<()> {
    conn.execute(
        "DELETE FROM note_documents_link WHERE source_doc_id = ?1",
        [source_doc_id],
    )?;
    for target in targets {
        conn.execute(
            "INSERT INTO note_documents_link (source_doc_id, target_doc_id, created_at)
             VALUES (?1, ?2, ?3)",
            rusqlite::params![source_doc_id, target, timestamp],
        )?;
    }
    Ok(())
}

pub fn parse_doc_ref_targets(content: &str) -> Vec<String> {
    let Ok(value) = serde_json::from_str::<serde_json::Value>(content) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    let mut seen = HashSet::new();
    collect_doc_ref_targets(&value, &mut out, &mut seen);
    out
}

fn collect_doc_ref_targets(
    value: &serde_json::Value,
    out: &mut Vec<String>,
    seen: &mut HashSet<String>,
) {
    match value {
        serde_json::Value::Object(map) => {
            if map.get("type").and_then(|v| v.as_str()) == Some("doc_ref") {
                if let Some(id) = map
                    .get("data")
                    .and_then(|data| data.get("doc_id"))
                    .and_then(|v| v.as_str())
                {
                    let id = id.trim();
                    if !id.is_empty() && seen.insert(id.to_string()) {
                        out.push(id.to_string());
                    }
                }
            }
            for value in map.values() {
                collect_doc_ref_targets(value, out, seen);
            }
        }
        serde_json::Value::Array(items) => {
            for item in items {
                collect_doc_ref_targets(item, out, seen);
            }
        }
        _ => {}
    }
}

pub fn tags(conn: &Connection, doc_id: &str) -> AppResult<Vec<Tag>> {
    let mut stmt = conn.prepare(
        "SELECT t.id, t.wid, t.name, t.color, t.created_at, t.updated_at
         FROM note_tags t
         JOIN note_tags_link l ON l.tag_id = t.id
         WHERE l.doc_id = ?1
         ORDER BY t.id ASC",
    )?;
    let rows = stmt.query_map([doc_id], map_tag_row)?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn remove_tag_link(conn: &Connection, doc_id: &str, tag_id: i64) -> AppResult<()> {
    conn.execute(
        "DELETE FROM note_tags_link WHERE doc_id = ?1 AND tag_id = ?2",
        rusqlite::params![doc_id, tag_id],
    )?;
    Ok(())
}

pub fn backlinks(conn: &Connection, doc_id: &str) -> AppResult<Vec<Document>> {
    let mut stmt = conn.prepare(&format!(
        "SELECT {COLUMNS_PREFIXED} FROM note_documents d
         JOIN note_documents_link l ON l.source_doc_id = d.id
         WHERE l.target_doc_id = ?1 AND d.is_delete = 0
         ORDER BY COALESCE(d.updated_at, d.created_at) DESC, d.id DESC"
    ))?;
    let rows = stmt.query_map([doc_id], map_row)?;
    collect_documents(rows)
}

pub fn graph(conn: &Connection, wid: Option<i64>) -> AppResult<GraphData> {
    let wid = resolve_wid(conn, wid)?;

    let nodes = {
        let mut stmt = conn.prepare(
            "SELECT id, title, emoji, is_favorite, is_lock FROM note_documents
             WHERE wid = ?1 AND is_delete = 0 AND type = 0
             ORDER BY id ASC",
        )?;
        let rows = stmt.query_map([wid], |row| {
            Ok(GraphNode {
                id: row.get(0)?,
                title: row.get(1)?,
                emoji: row.get(2)?,
                is_favorite: row.get(3)?,
                is_lock: row.get(4)?,
            })
        })?;
        let mut out = Vec::new();
        for row in rows {
            out.push(row?);
        }
        out
    };

    let edges = {
        let mut stmt = conn.prepare(
            "SELECT source_doc_id, target_doc_id FROM note_documents_link
             WHERE source_doc_id IN (
                 SELECT id FROM note_documents
                 WHERE wid = ?1 AND is_delete = 0 AND type = 0
             )",
        )?;
        let rows = stmt.query_map([wid], |row| {
            Ok(GraphEdge {
                source: row.get(0)?,
                target: row.get(1)?,
            })
        })?;
        let mut out = Vec::new();
        for row in rows {
            out.push(row?);
        }
        out
    };

    Ok(GraphData { nodes, edges })
}

pub fn ids_by_wid(conn: &Connection, wid: i64) -> AppResult<Vec<String>> {
    let mut stmt = conn.prepare("SELECT id FROM note_documents WHERE wid = ?1")?;
    let rows = stmt.query_map([wid], |row| row.get::<_, String>(0))?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn ids_trashed_by_wid(conn: &Connection, wid: i64) -> AppResult<Vec<String>> {
    let mut stmt =
        conn.prepare("SELECT id FROM note_documents WHERE wid = ?1 AND is_delete = 1")?;
    let rows = stmt.query_map([wid], |row| row.get::<_, String>(0))?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn delete_many_cascade(conn: &Connection, doc_ids: &[String]) -> AppResult<()> {
    if doc_ids.is_empty() {
        return Ok(());
    }
    let placeholders = placeholders(doc_ids.len());
    let params: Vec<&str> = doc_ids.iter().map(|id| id.as_str()).collect();
    let iter = || params.iter().copied();

    conn.execute(
        &format!("DELETE FROM note_tags_link WHERE doc_id IN ({placeholders})"),
        params_from_iter(iter()),
    )?;
    conn.execute(
        &format!(
            "DELETE FROM note_documents_link
             WHERE source_doc_id IN ({placeholders}) OR target_doc_id IN ({placeholders})"
        ),
        params_from_iter(iter().chain(iter())),
    )?;
    conn.execute(
        &format!("DELETE FROM note_document_versions WHERE doc_id IN ({placeholders})"),
        params_from_iter(iter()),
    )?;
    conn.execute(
        &format!("DELETE FROM note_documents_ext WHERE doc_id IN ({placeholders})"),
        params_from_iter(iter()),
    )?;
    conn.execute(
        &format!("DELETE FROM note_documents WHERE id IN ({placeholders})"),
        params_from_iter(iter()),
    )?;
    Ok(())
}

fn placeholders(n: usize) -> String {
    std::iter::repeat_n("?", n).collect::<Vec<_>>().join(",")
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::common::migration;

    fn memory_conn() -> Connection {
        let mut conn = Connection::open_in_memory().unwrap();
        migration::migrate(&mut conn).unwrap();
        conn
    }

    fn link_targets(conn: &Connection, source_doc_id: &str) -> Vec<String> {
        let mut stmt = conn
            .prepare("SELECT target_doc_id FROM note_documents_link WHERE source_doc_id = ?1 ORDER BY id ASC")
            .unwrap();
        let rows = stmt
            .query_map([source_doc_id], |row| row.get::<_, String>(0))
            .unwrap();
        rows.map(|row| row.unwrap()).collect()
    }

    #[test]
    fn parse_doc_ref_targets_collects_and_dedups() {
        let json = r#"{
            "document": {
                "type": "page",
                "children": [
                    {"type": "doc_ref", "data": {"doc_id": "a"}},
                    {"type": "paragraph", "data": {"delta": []}, "children": [
                        {"type": "doc_ref", "data": {"doc_id": "b"}}
                    ]},
                    {"type": "doc_ref", "data": {"doc_id": "a"}},
                    {"type": "doc_ref", "data": {"doc_id": "   "}},
                    {"type": "doc_ref", "data": {}},
                    {"type": "paragraph", "data": {"delta": []}}
                ]
            }
        }"#;
        assert_eq!(
            parse_doc_ref_targets(json),
            vec!["a".to_string(), "b".to_string()]
        );
    }

    #[test]
    fn parse_doc_ref_targets_handles_invalid_input() {
        assert!(parse_doc_ref_targets("").is_empty());
        assert!(parse_doc_ref_targets("not json").is_empty());
        assert!(parse_doc_ref_targets("[]").is_empty());
        assert!(parse_doc_ref_targets(r#"{"document":{}}"#).is_empty());
    }

    #[test]
    fn journals_are_documents_with_calendar_queries() {
        let conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "测试空间", true).unwrap();

        let doc = insert(&conn, wid, Some("普通文档"), None, 0).unwrap();
        let j1 = insert(&conn, wid, Some("2026-12-08"), None, 1).unwrap();
        let j2 = insert(&conn, wid, Some("2026-12-09"), None, 1).unwrap();

        // 日记属于文档，出现在全部文档视图中，仅 kind/图标不同
        let all = list(&conn, Some(wid)).unwrap();
        assert_eq!(all.len(), 3);
        assert!(all.iter().any(|d| d.id == doc && d.kind == 0));
        assert!(all.iter().any(|d| d.id == j1 && d.kind == KIND_JOURNAL));
        assert!(all.iter().any(|d| d.id == j2 && d.kind == KIND_JOURNAL));

        set_favorite(&conn, &j1, true).unwrap();
        let favorites = favorites(&conn, Some(wid)).unwrap();
        assert_eq!(favorites.len(), 1);
        assert_eq!(favorites[0].id, j1);

        let journal_list = journals(&conn, Some(wid)).unwrap();
        assert_eq!(journal_list.len(), 2);
        assert_eq!(journal_list[0].id, j1);
        assert_eq!(journal_list[1].id, j2);
        assert!(journal_list.iter().all(|d| d.kind == KIND_JOURNAL));

        assert_eq!(
            find_journal_by_title(&conn, wid, "2026-12-09").unwrap().unwrap().id,
            j2
        );
        assert!(find_journal_by_title(&conn, wid, "2026-12-10")
            .unwrap()
            .is_none());

        move_to_trash(&conn, &j2).unwrap();
        assert!(find_journal_by_title(&conn, wid, "2026-12-09")
            .unwrap()
            .is_none());
        assert_eq!(journals(&conn, Some(wid)).unwrap().len(), 1);
        assert_eq!(trash(&conn, Some(wid)).unwrap().len(), 1);
    }

    #[test]
    fn create_journal_validates_and_is_idempotent() {
        let mut conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "测试空间", true).unwrap();

        assert!(crate::domain::document::create_journal(
            &mut conn,
            Some(wid),
            "2026/12/09"
        )
        .is_err());

        let first =
            crate::domain::document::create_journal(&mut conn, Some(wid), "2026-12-09").unwrap();
        assert_eq!(first.title.as_deref(), Some("2026-12-09"));
        assert_eq!(first.kind, KIND_JOURNAL);

        let again =
            crate::domain::document::create_journal(&mut conn, Some(wid), "2026-12-09").unwrap();
        assert_eq!(again.id, first.id);
        assert_eq!(journals(&conn, Some(wid)).unwrap().len(), 1);
    }

    #[test]
    fn graph_excludes_journals() {
        let conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "测试空间", true).unwrap();
        let doc = insert(&conn, wid, Some("文档"), None, 0).unwrap();
        let journal = insert(&conn, wid, Some("2026-12-09"), None, 1).unwrap();

        let data = graph(&conn, Some(wid)).unwrap();
        assert_eq!(data.nodes.len(), 1);
        assert_eq!(data.nodes[0].id, doc);

        // 日记引用文档：源不是普通文档，边不计入图谱
        conn.execute(
            "INSERT INTO note_documents_link (source_doc_id, target_doc_id, created_at)
             VALUES (?1, ?2, ?3)",
            rusqlite::params![journal, doc, crate::common::now()],
        )
        .unwrap();
        let data = graph(&conn, Some(wid)).unwrap();
        assert!(data.edges.is_empty());

        // 文档引用日记：边会返回，但目标不是图谱节点，渲染层会忽略
        conn.execute(
            "INSERT INTO note_documents_link (source_doc_id, target_doc_id, created_at)
             VALUES (?1, ?2, ?3)",
            rusqlite::params![doc, journal, crate::common::now()],
        )
        .unwrap();
        let data = graph(&conn, Some(wid)).unwrap();
        assert_eq!(data.nodes.len(), 1);
        assert_eq!(data.edges.len(), 1);
        assert_eq!(data.edges[0].target.as_deref(), Some(journal.as_str()));
    }

    #[test]
    fn overview_counts_limits_and_orders_top_tags() {
        let mut conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "测试空间", true).unwrap();

        let mut ids = Vec::new();
        for i in 0..10 {
            ids.push(insert(&conn, wid, Some(&format!("文档{i}")), None, 0).unwrap());
        }
        set_favorite(&conn, &ids[0], true).unwrap();
        set_favorite(&conn, &ids[1], true).unwrap();
        move_to_trash(&conn, &ids[2]).unwrap();

        crate::domain::tag::create(&mut conn, Some(wid), "标签A", None).unwrap();
        crate::domain::tag::create(&mut conn, Some(wid), "标签B", None).unwrap();
        for id in ids.iter().take(3) {
            crate::domain::tag::add_to_document(&mut conn, id, "标签A", None).unwrap();
        }
        crate::domain::tag::add_to_document(&mut conn, &ids[3], "标签B", None).unwrap();

        let overview = overview(&conn, Some(wid)).unwrap();
        assert_eq!(overview.total, 9);
        assert_eq!(overview.trash_total, 1);
        assert_eq!(overview.favorite_total, 2);
        assert_eq!(overview.recent_total, 9);
        assert_eq!(overview.recent_documents.len(), 7);
        assert_eq!(overview.top_tags.len(), 2);
        assert_eq!(overview.top_tags[0].name, "标签A");
        assert_eq!(overview.top_tags[0].doc_count, 2);
        assert_eq!(overview.top_tags[1].name, "标签B");
        assert_eq!(overview.top_tags[1].doc_count, 1);
    }

    #[test]
    fn set_content_syncs_links_and_is_idempotent() {
        let conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "测试空间", true).unwrap();
        let source = insert(&conn, wid, Some("源文档"), None, 0).unwrap();
        let target_a = insert(&conn, wid, Some("目标 A"), None, 0).unwrap();
        let target_b = insert(&conn, wid, Some("目标 B"), None, 0).unwrap();

        let content = format!(
            r#"{{"document":{{"type":"page","children":[
                {{"type":"doc_ref","data":{{"doc_id":"{target_a}"}}}},
                {{"type":"doc_ref","data":{{"doc_id":"{target_b}"}}}},
                {{"type":"doc_ref","data":{{"doc_id":"{target_a}"}}}}
            ]}}}}"#
        );

        set_content(&conn, &source, &content, Some("正文")).unwrap();
        assert_eq!(
            link_targets(&conn, &source),
            vec![target_a.clone(), target_b.clone()]
        );

        set_content(&conn, &source, &content, Some("正文")).unwrap();
        assert_eq!(
            link_targets(&conn, &source),
            vec![target_a.clone(), target_b.clone()]
        );

        let content_after = format!(
            r#"{{"document":{{"type":"page","children":[
                {{"type":"doc_ref","data":{{"doc_id":"{target_b}"}}}}
            ]}}}}"#
        );
        set_content(&conn, &source, &content_after, None).unwrap();
        assert_eq!(link_targets(&conn, &source), vec![target_b.clone()]);
    }

    #[test]
    fn space_checkup_counts_all_dimensions() {
        let mut conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "体检空间", true).unwrap();

        // A：有标题、有内容、引用 B、挂了标签 T1
        let a = insert(&conn, wid, Some("A"), None, 0).unwrap();
        // B：无标题、无内容，被 A 引用（不算孤立文档）
        let b = insert(&conn, wid, None, None, 0).unwrap();
        let content_a = format!(
            r#"{{"document":{{"children":[{{"type":"doc_ref","data":{{"doc_id":"{b}"}}}}]}}}}"#
        );
        set_content(&conn, &a, &content_a, Some("内容A")).unwrap();
        // D：有标题、无内容、无任何链接（孤立文档）
        let _d = insert(&conn, wid, Some("D"), None, 0).unwrap();
        // J：日记，无链接无内容（不计入孤立文档）
        let _j = insert(&conn, wid, Some("2026-12-09"), None, 1).unwrap();

        crate::domain::tag::create(&mut conn, Some(wid), "T1", None).unwrap();
        crate::domain::tag::add_to_document(&mut conn, &a, "T1", None).unwrap();
        crate::domain::tag::create(&mut conn, Some(wid), "T2", None).unwrap();

        let stats = space_checkup(&conn, Some(wid)).unwrap();
        assert_eq!(stats.orphan_documents, 1);
        assert_eq!(stats.orphan_tags, 1);
        assert_eq!(stats.empty_documents, 3);
        assert_eq!(stats.untitled_documents, 1);
    }

    #[test]
    fn filter_page_applies_all_dimensions_and_pages() {
        let mut conn = memory_conn();
        let wid = crate::repository::workspace::insert(&conn, "筛选空间", true).unwrap();

        let doc = insert(&conn, wid, Some("苹果文档"), None, 0).unwrap();
        let untitled = insert(&conn, wid, None, None, 0).unwrap();
        let journal = insert(&conn, wid, Some("2026-12-19"), None, 1).unwrap();

        set_content(&conn, &doc, r#"{"document":{}}"#, Some("正文")).unwrap();
        set_favorite(&conn, &doc, true).unwrap();
        set_lock(&conn, &journal, true).unwrap();

        for (id, created, updated) in [
            (&doc, "2026-12-01 10:00:00", "2026-12-05 10:00:00"),
            (&untitled, "2026-12-18 09:00:00", "2026-12-18 09:00:00"),
            (&journal, "2026-12-19 08:00:00", "2026-12-19 08:00:00"),
        ] {
            conn.execute(
                "UPDATE note_documents SET created_at = ?2, updated_at = ?3 WHERE id = ?1",
                rusqlite::params![id, created, updated],
            )
            .unwrap();
        }

        let tag = crate::domain::tag::create(&mut conn, Some(wid), "标签A", None).unwrap();
        crate::domain::tag::add_to_document(&mut conn, &doc, "标签A", None).unwrap();

        let page = filter_page(&conn, Some(wid), &DocumentFilter::default(), 0, 50).unwrap();
        assert_eq!(page.total, 3);

        let mut filter = DocumentFilter::default();
        filter.kind = KIND_JOURNAL;
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, journal);

        let mut filter = DocumentFilter::default();
        filter.anomaly = 0;
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, untitled);

        let mut filter = DocumentFilter::default();
        filter.anomaly = 1;
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 2);

        let mut filter = DocumentFilter::default();
        filter.title_keyword = Some("  苹果  ".to_string());
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, doc);

        let mut filter = DocumentFilter::default();
        filter.tag_id = Some(tag.id);
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, doc);

        let mut filter = DocumentFilter::default();
        filter.favorite = 1;
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, doc);

        let mut filter = DocumentFilter::default();
        filter.lock = 1;
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, journal);

        let mut filter = DocumentFilter::default();
        filter.created_after = Some("2026-12-17 00:00:00".to_string());
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 2);

        let mut filter = DocumentFilter::default();
        filter.created_after = Some("2026-12-01 00:00:00".to_string());
        filter.created_before = Some("2026-12-18 23:59:59".to_string());
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 2);

        let mut filter = DocumentFilter::default();
        filter.updated_before = Some("2026-12-06 00:00:00".to_string());
        let page = filter_page(&conn, Some(wid), &filter, 0, 50).unwrap();
        assert_eq!(page.total, 1);
        assert_eq!(page.items[0].id, doc);

        let page = filter_page(&conn, Some(wid), &DocumentFilter::default(), 1, 1).unwrap();
        assert_eq!(page.total, 3);
        assert_eq!(page.items.len(), 1);
        assert_eq!(page.items[0].id, untitled);
    }
}
