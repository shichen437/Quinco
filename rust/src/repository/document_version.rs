use rusqlite::{Connection, OptionalExtension};

use crate::common::error::{AppError, AppResult};
use crate::common::now;
use crate::domain::document::{DocumentVersion, MAX_AUTO_VERSIONS, MAX_PINNED_VERSIONS};

pub fn archive_due(conn: &Connection) -> AppResult<usize> {
    let mut stmt = conn.prepare(
        "SELECT d.id FROM note_documents d
         JOIN note_documents_ext e ON e.doc_id = d.id
         WHERE d.is_delete = 0
           AND e.updated_at >= COALESCE(
                 (SELECT MAX(created_at) FROM note_document_versions WHERE doc_id = d.id),
                 ''
               )",
    )?;
    let ids: Vec<String> = stmt
        .query_map([], |row| row.get(0))?
        .collect::<Result<_, _>>()?;
    drop(stmt);

    let tx = conn.unchecked_transaction()?;
    let mut archived = 0usize;
    for id in ids {
        let current = tx
            .query_row(
                "SELECT content, plain_text FROM note_documents_ext WHERE doc_id = ?1",
                [&id],
                |row| {
                    Ok((
                        row.get::<_, Option<String>>(0)?,
                        row.get::<_, Option<String>>(1)?,
                    ))
                },
            )
            .optional()?;
        let Some((content, plain_text)) = current else {
            continue;
        };

        let latest: Option<String> = tx
            .query_row(
                "SELECT content FROM note_document_versions
                 WHERE doc_id = ?1 ORDER BY id DESC LIMIT 1",
                [&id],
                |row| row.get(0),
            )
            .optional()?;
        if latest.as_deref() == content.as_deref() {
            continue;
        }

        tx.execute(
            "INSERT INTO note_document_versions (doc_id, content, plain_text, pinned, created_at)
             VALUES (?1, ?2, ?3, 0, ?4)",
            rusqlite::params![id, content.unwrap_or_default(), plain_text, now()],
        )?;
        trim_unpinned(&tx, &id)?;
        archived += 1;
    }
    tx.commit()?;
    Ok(archived)
}

fn trim_unpinned(conn: &Connection, doc_id: &str) -> AppResult<()> {
    conn.execute(
        "DELETE FROM note_document_versions
         WHERE doc_id = ?1 AND pinned = 0 AND id NOT IN (
             SELECT id FROM note_document_versions
             WHERE doc_id = ?1 AND pinned = 0
             ORDER BY id DESC LIMIT ?2
         )",
        rusqlite::params![doc_id, MAX_AUTO_VERSIONS as i64],
    )?;
    Ok(())
}

pub fn list(conn: &Connection, doc_id: &str) -> AppResult<Vec<DocumentVersion>> {
    let mut stmt = conn.prepare(
        "SELECT id, doc_id, plain_text, pinned, created_at
         FROM note_document_versions
         WHERE doc_id = ?1
         ORDER BY id DESC",
    )?;
    let rows = stmt.query_map([doc_id], |row| {
        Ok(DocumentVersion {
            id: row.get(0)?,
            doc_id: row.get(1)?,
            plain_text: row.get(2)?,
            pinned: row.get::<_, i64>(3)? != 0,
            created_at: row.get(4)?,
        })
    })?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}

pub fn content(conn: &Connection, version_id: i64) -> AppResult<Option<String>> {
    conn.query_row(
        "SELECT content FROM note_document_versions WHERE id = ?1",
        [version_id],
        |row| row.get(0),
    )
    .optional()
    .map_err(Into::into)
}

pub fn set_pinned(conn: &Connection, version_id: i64, pinned: bool) -> AppResult<()> {
    let doc_id: Option<String> = conn
        .query_row(
            "SELECT doc_id FROM note_document_versions WHERE id = ?1",
            [version_id],
            |row| row.get(0),
        )
        .optional()?;
    let Some(doc_id) = doc_id else {
        return Err(AppError::not_found("历史版本不存在"));
    };

    if pinned {
        let already_pinned: i64 = conn.query_row(
            "SELECT COUNT(*) FROM note_document_versions
             WHERE doc_id = ?1 AND pinned = 1 AND id <> ?2",
            rusqlite::params![doc_id, version_id],
            |row| row.get(0),
        )?;
        if already_pinned >= MAX_PINNED_VERSIONS {
            return Err(AppError::invalid(format!(
                "每篇文档最多固定 {MAX_PINNED_VERSIONS} 个历史版本"
            )));
        }
    }

    conn.execute(
        "UPDATE note_document_versions SET pinned = ?1 WHERE id = ?2",
        rusqlite::params![pinned, version_id],
    )?;
    Ok(())
}

pub fn restore(conn: &Connection, version_id: i64) -> AppResult<()> {
    let row: Option<(String, String, Option<String>)> = conn
        .query_row(
            "SELECT doc_id, content, plain_text FROM note_document_versions WHERE id = ?1",
            [version_id],
            |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
        )
        .optional()?;
    let Some((doc_id, content, plain_text)) = row else {
        return Err(AppError::not_found("历史版本不存在"));
    };
    crate::repository::document::set_content(conn, &doc_id, &content, plain_text.as_deref())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::common::migration;
    use crate::repository::workspace;

    fn memory_conn() -> Connection {
        let mut conn = Connection::open_in_memory().unwrap();
        migration::migrate(&mut conn).unwrap();
        conn
    }

    fn wid_of(conn: &Connection) -> i64 {
        workspace::insert(conn, "测试空间", true).unwrap()
    }

    fn new_doc(conn: &Connection, wid: i64, title: &str) -> String {
        crate::repository::document::insert(conn, wid, Some(title), None, 0).unwrap()
    }

    fn ext_updated_at(conn: &Connection, doc_id: &str) -> String {
        conn.query_row(
            "SELECT updated_at FROM note_documents_ext WHERE doc_id = ?1",
            [doc_id],
            |row| row.get::<_, Option<String>>(0),
        )
        .unwrap()
        .unwrap()
    }

    #[test]
    fn archive_skips_unchanged_and_keeps_latest_only() {
        let conn = memory_conn();
        let wid = wid_of(&conn);
        let doc = new_doc(&conn, wid, "文档");

        crate::repository::document::set_content(&conn, &doc, "{\"a\":1}", None).unwrap();
        assert_eq!(archive_due(&conn).unwrap(), 1);
        assert_eq!(list(&conn, &doc).unwrap().len(), 1);

        crate::repository::document::set_content(&conn, &doc, "{\"a\":1}", None).unwrap();
        let snapshot = content(&conn, list(&conn, &doc).unwrap()[0].id)
            .unwrap()
            .unwrap();
        crate::repository::document::set_content(&conn, &doc, &snapshot, None).unwrap();
        assert_eq!(archive_due(&conn).unwrap(), 0);
        assert_eq!(list(&conn, &doc).unwrap().len(), 1);

        crate::repository::document::set_content(&conn, &doc, "{\"a\":2}", None).unwrap();
        assert_eq!(archive_due(&conn).unwrap(), 1);
        assert_eq!(list(&conn, &doc).unwrap().len(), 2);
    }

    #[test]
    fn archive_rolls_to_max_auto_versions_but_keeps_pinned() {
        let conn = memory_conn();
        let wid = wid_of(&conn);
        let doc = new_doc(&conn, wid, "滚动");

        for i in 0..(MAX_AUTO_VERSIONS + 5) {
            crate::repository::document::set_content(&conn, &doc, &format!("{{\"v\":{i}}}"), None)
                .unwrap();
            archive_due(&conn).unwrap();
        }

        let versions = list(&conn, &doc).unwrap();
        assert_eq!(versions.len(), MAX_AUTO_VERSIONS);

        let newest = versions.first().unwrap().id;
        set_pinned(&conn, newest, true).unwrap();

        for i in 0..5 {
            crate::repository::document::set_content(&conn, &doc, &format!("{{\"w\":{i}}}"), None)
                .unwrap();
            archive_due(&conn).unwrap();
        }

        let after = list(&conn, &doc).unwrap();
        assert_eq!(after.len(), MAX_AUTO_VERSIONS + 1);
        assert!(after.iter().any(|v| v.id == newest && v.pinned));
    }

    #[test]
    fn pin_limit_is_enforced_per_document() {
        let conn = memory_conn();
        let wid = wid_of(&conn);
        let doc = new_doc(&conn, wid, "固定上限");
        let other = new_doc(&conn, wid, "另一篇");

        for i in 0..MAX_PINNED_VERSIONS {
            crate::repository::document::set_content(&conn, &doc, &format!("{{\"v\":{i}}}"), None)
                .unwrap();
            archive_due(&conn).unwrap();
            let id = list(&conn, &doc).unwrap().first().unwrap().id;
            set_pinned(&conn, id, true).unwrap();
        }

        crate::repository::document::set_content(&conn, &doc, "{\"v\":999}", None).unwrap();
        archive_due(&conn).unwrap();
        let extra = list(&conn, &doc).unwrap().first().unwrap().id;
        assert!(set_pinned(&conn, extra, true).is_err());

        crate::repository::document::set_content(&conn, &other, "{\"x\":1}", None).unwrap();
        archive_due(&conn).unwrap();
        let other_id = list(&conn, &other).unwrap().first().unwrap().id;
        assert!(set_pinned(&conn, other_id, true).is_ok());
    }

    #[test]
    fn restore_writes_snapshot_back_to_document() {
        let conn = memory_conn();
        let wid = wid_of(&conn);
        let doc = new_doc(&conn, wid, "恢复");

        crate::repository::document::set_content(&conn, &doc, "{\"v\":1}", Some("一")).unwrap();
        archive_due(&conn).unwrap();
        crate::repository::document::set_content(&conn, &doc, "{\"v\":2}", Some("二")).unwrap();
        archive_due(&conn).unwrap();

        let first = list(&conn, &doc).unwrap().last().unwrap().id;
        restore(&conn, first).unwrap();

        let current = crate::repository::document::content(&conn, &doc)
            .unwrap()
            .unwrap();
        assert_eq!(current.content.as_deref(), Some("{\"v\":1}"));
        assert_eq!(current.plain_text.as_deref(), Some("一"));
        assert!(!ext_updated_at(&conn, &doc).is_empty());
    }

    #[test]
    fn cascade_delete_removes_versions() {
        let conn = memory_conn();
        let wid = wid_of(&conn);
        let doc = new_doc(&conn, wid, "删除");
        crate::repository::document::set_content(&conn, &doc, "{\"v\":1}", None).unwrap();
        archive_due(&conn).unwrap();
        assert_eq!(list(&conn, &doc).unwrap().len(), 1);

        crate::repository::document::delete_many_cascade(&conn, &[doc.clone()]).unwrap();
        assert!(list(&conn, &doc).unwrap().is_empty());
    }
}
