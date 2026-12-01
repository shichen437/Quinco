use std::collections::HashSet;

use rusqlite::Connection;

use crate::common::error::AppResult;
use crate::common::now;

include!(concat!(env!("OUT_DIR"), "/migrations_gen.rs"));

pub fn migrate(conn: &mut Connection) -> AppResult<()> {
    conn.execute_batch(
        "CREATE TABLE IF NOT EXISTS schema_migrations (
            version TEXT PRIMARY KEY,
            applied_at TEXT NOT NULL
        );",
    )?;

    let applied = {
        let mut stmt = conn.prepare("SELECT version FROM schema_migrations")?;
        let rows = stmt.query_map([], |row| row.get::<_, String>(0))?;
        let mut versions = HashSet::new();
        for row in rows {
            versions.insert(row?);
        }
        versions
    };

    for (version, sql) in MIGRATIONS.iter() {
        if applied.contains(*version) {
            continue;
        }

        let tx = conn.transaction()?;
        tx.execute_batch(sql)?;
        tx.execute(
            "INSERT INTO schema_migrations (version, applied_at) VALUES (?1, ?2)",
            rusqlite::params![*version, now()],
        )?;
        tx.commit()?;
    }

    Ok(())
}
