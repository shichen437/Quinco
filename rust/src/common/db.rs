use std::env;
use std::path::PathBuf;
use std::sync::{Mutex, MutexGuard};
use std::time::Duration;

use rusqlite::Connection;

use crate::common::error::{AppError, AppResult};
use crate::common::migration;

pub struct Db {
    pub conn: Connection,
}

static DB: Mutex<Option<Db>> = Mutex::new(None);
static DB_PATH: Mutex<String> = Mutex::new(String::new());

fn lock<T>(mutex: &'static Mutex<T>) -> MutexGuard<'static, T> {
    mutex
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

pub fn set_db_path(path: &str) -> AppResult<()> {
    let conn = open_connection(path)?;
    let mut slot = lock(&DB);
    *slot = Some(Db { conn });
    let mut stored = lock(&DB_PATH);
    *stored = path.to_string();
    Ok(())
}

pub fn database_path() -> String {
    let stored = lock(&DB_PATH);
    if stored.is_empty() {
        drop(stored);
        default_db_path()
    } else {
        stored.clone()
    }
}

pub fn with_conn<T>(f: impl FnOnce(&Connection) -> AppResult<T>) -> AppResult<T> {
    let mut slot = lock(&DB);
    ensure_opened(&mut slot)?;
    let db = slot.as_ref().expect("connection is opened");
    f(&db.conn)
}

pub fn with_conn_mut<T>(f: impl FnOnce(&mut Connection) -> AppResult<T>) -> AppResult<T> {
    let mut slot = lock(&DB);
    ensure_opened(&mut slot)?;
    let db = slot.as_mut().expect("connection is opened");
    f(&mut db.conn)
}

fn ensure_opened(slot: &mut Option<Db>) -> AppResult<()> {
    if slot.is_some() {
        return Ok(());
    }
    let path = {
        let stored = lock(&DB_PATH);
        if stored.is_empty() {
            default_db_path()
        } else {
            stored.clone()
        }
    };
    *slot = Some(Db {
        conn: open_connection(&path)?,
    });
    Ok(())
}

fn default_db_path() -> String {
    if let Ok(home) = env::var("HOME") {
        if !home.is_empty() && home != "/" {
            return PathBuf::from(home)
                .join("quinco.db")
                .to_string_lossy()
                .into_owned();
        }
    }
    env::temp_dir()
        .join("quinco.db")
        .to_string_lossy()
        .into_owned()
}

fn open_connection(path: &str) -> AppResult<Connection> {
    let mut conn = Connection::open(path)
        .map_err(|err| AppError::new("db_open", format!("无法打开数据库文件 {path}: {err}")))?;

    conn.busy_timeout(Duration::from_secs(5))
        .map_err(|err| AppError::db(format!("设置 busy_timeout 失败: {err}")))?;

    conn.execute_batch(
        "PRAGMA journal_mode = WAL;
         PRAGMA synchronous = NORMAL;
         PRAGMA foreign_keys = ON;",
    )
    .map_err(|err| AppError::db(format!("初始化数据库参数失败: {err}")))?;

    migration::migrate(&mut conn)?;

    Ok(conn)
}
