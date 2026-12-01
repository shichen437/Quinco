use crate::common::db;
use crate::common::error::AppError;
use crate::domain::workspace::{self, Workspace};
use crate::repository;

pub async fn workspace_list() -> Result<Vec<Workspace>, AppError> {
    db::with_conn(repository::workspace::list)
}

pub async fn workspace_create(name: String) -> Result<Workspace, AppError> {
    db::with_conn_mut(|conn| workspace::create(conn, &name))
}

pub async fn workspace_get(id: i64) -> Result<Workspace, AppError> {
    db::with_conn(|conn| repository::workspace::get(conn, id))
}

pub async fn workspace_rename(id: i64, name: String) -> Result<(), AppError> {
    db::with_conn(|conn| workspace::rename(conn, id, &name))
}

pub async fn workspace_set_color(id: i64, color: Option<String>) -> Result<(), AppError> {
    db::with_conn(|conn| workspace::set_color(conn, id, color))
}

pub async fn workspace_set_emoji(id: i64, emoji: Option<String>) -> Result<(), AppError> {
    db::with_conn(|conn| workspace::set_emoji(conn, id, emoji))
}

pub async fn workspace_switch(id: i64) -> Result<(), AppError> {
    db::with_conn_mut(|conn| workspace::switch(conn, id))
}

pub async fn workspace_delete(id: i64) -> Result<(), AppError> {
    db::with_conn_mut(|conn| workspace::delete(conn, id))
}

pub async fn workspace_reset(id: i64) -> Result<(), AppError> {
    db::with_conn_mut(|conn| workspace::reset(conn, id))
}
