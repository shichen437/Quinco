use crate::common::db;
use crate::common::error::AppError;
use crate::domain::document::Document;
use crate::domain::tag::{self, Tag};
use crate::repository;

pub async fn tag_create(
    wid: Option<i64>,
    name: String,
    color: Option<String>,
) -> Result<Tag, AppError> {
    db::with_conn_mut(|conn| tag::create(conn, wid, &name, color))
}

pub async fn tag_list(wid: Option<i64>) -> Result<Vec<Tag>, AppError> {
    db::with_conn(|conn| repository::tag::list(conn, wid))
}

pub async fn tag_delete(id: i64) -> Result<(), AppError> {
    db::with_conn(|conn| tag::delete(conn, id))
}

pub async fn tag_update(
    id: i64,
    name: Option<String>,
    color: Option<String>,
) -> Result<(), AppError> {
    db::with_conn(|conn| tag::update(conn, id, name, color))
}

pub async fn tag_documents(id: i64) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| repository::tag::documents(conn, id))
}
