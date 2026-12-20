use crate::common::db;
use crate::common::error::AppError;
use crate::domain::document::{
    self, Document, DocumentContent, DocumentFilter, DocumentOverview, DocumentPage,
    DocumentVersion, DocumentVersionContent,
};
use crate::domain::graph::GraphData;
use crate::domain::tag::{self, Tag};
use crate::repository;

pub async fn document_list(wid: Option<i64>) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| repository::document::list(conn, wid))
}

pub async fn document_list_page(
    wid: Option<i64>,
    offset: i64,
    limit: i64,
) -> Result<DocumentPage, AppError> {
    db::with_conn(|conn| repository::document::list_page(conn, wid, offset, limit))
}

pub async fn document_filter_page(
    wid: Option<i64>,
    filter: DocumentFilter,
    offset: i64,
    limit: i64,
) -> Result<DocumentPage, AppError> {
    db::with_conn(|conn| repository::document::filter_page(conn, wid, &filter, offset, limit))
}

pub async fn document_overview(wid: Option<i64>) -> Result<DocumentOverview, AppError> {
    db::with_conn(|conn| repository::document::overview(conn, wid))
}

pub async fn document_init(
    wid: Option<i64>,
    title: Option<String>,
    emoji: Option<String>,
    content: Option<String>,
) -> Result<Document, AppError> {
    db::with_conn_mut(|conn| document::create(conn, wid, title, emoji, content))
}

pub async fn journal_list(wid: Option<i64>) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| document::journals(conn, wid))
}

pub async fn journal_create(wid: Option<i64>, date: String) -> Result<Document, AppError> {
    db::with_conn_mut(|conn| document::create_journal(conn, wid, &date))
}

pub async fn document_get(id: String) -> Result<Document, AppError> {
    db::with_conn(|conn| repository::document::get(conn, &id))
}

pub async fn document_tags(id: String) -> Result<Vec<Tag>, AppError> {
    db::with_conn(|conn| repository::document::tags(conn, &id))
}

pub async fn document_add_tag(
    id: String,
    name: String,
    color: Option<String>,
) -> Result<Tag, AppError> {
    db::with_conn_mut(|conn| tag::add_to_document(conn, &id, &name, color))
}

pub async fn document_remove_tag(id: String, tag_id: i64) -> Result<(), AppError> {
    db::with_conn(|conn| tag::remove_from_document(conn, &id, tag_id))
}

pub async fn document_graph(wid: Option<i64>) -> Result<GraphData, AppError> {
    db::with_conn(|conn| repository::document::graph(conn, wid))
}

pub async fn document_backlinks(id: String) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| repository::document::backlinks(conn, &id))
}

pub async fn document_get_content(id: String) -> Result<DocumentContent, AppError> {
    db::with_conn(|conn| document::get_content(conn, &id))
}

pub async fn document_set_content(
    id: String,
    content: String,
    plain_text: Option<String>,
) -> Result<(), AppError> {
    db::with_conn(|conn| document::set_content(conn, &id, &content, plain_text.as_deref()))
}

pub async fn document_set_title(id: String, title: Option<String>) -> Result<(), AppError> {
    db::with_conn(|conn| document::set_title(conn, &id, title))
}

pub async fn document_set_emoji(id: String, emoji: Option<String>) -> Result<(), AppError> {
    db::with_conn(|conn| document::set_emoji(conn, &id, emoji))
}

pub async fn document_favorites(wid: Option<i64>) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| repository::document::favorites(conn, wid))
}

pub async fn document_set_favorite(id: String, favorite: bool) -> Result<(), AppError> {
    db::with_conn(|conn| document::set_favorite(conn, &id, favorite))
}

pub async fn document_set_lock(id: String, lock: bool) -> Result<(), AppError> {
    db::with_conn(|conn| document::set_lock(conn, &id, lock))
}

pub async fn document_move_to_trash(id: String) -> Result<(), AppError> {
    db::with_conn(|conn| document::move_to_trash(conn, &id))
}

pub async fn document_trash_list(wid: Option<i64>) -> Result<Vec<Document>, AppError> {
    db::with_conn(|conn| repository::document::trash(conn, wid))
}

pub async fn document_trash_page(
    wid: Option<i64>,
    offset: i64,
    limit: i64,
) -> Result<DocumentPage, AppError> {
    db::with_conn(|conn| repository::document::trash_page(conn, wid, offset, limit))
}

pub async fn document_empty_trash(wid: Option<i64>) -> Result<(), AppError> {
    db::with_conn_mut(|conn| {
        let wid = repository::workspace::resolve_wid(conn, wid)?;
        let ids = repository::document::ids_trashed_by_wid(conn, wid)?;
        repository::document::delete_many_cascade(conn, &ids)
    })
}

pub async fn document_restore(id: String) -> Result<(), AppError> {
    db::with_conn(|conn| document::restore(conn, &id))
}

pub async fn document_delete(id: String) -> Result<(), AppError> {
    db::with_conn(|conn| document::delete(conn, &id))
}

pub async fn document_history_archive_due() -> Result<i64, AppError> {
    db::with_conn(|conn| repository::document_version::archive_due(conn).map(|n| n as i64))
}

pub async fn document_history_list(id: String) -> Result<Vec<DocumentVersion>, AppError> {
    db::with_conn(|conn| repository::document_version::list(conn, &id))
}

pub async fn document_history_content(version_id: i64) -> Result<DocumentVersionContent, AppError> {
    let content = db::with_conn(|conn| repository::document_version::content(conn, version_id))?;
    match content {
        Some(content) => Ok(DocumentVersionContent { content }),
        None => Err(AppError::not_found("历史版本不存在")),
    }
}

pub async fn document_history_set_pinned(version_id: i64, pinned: bool) -> Result<(), AppError> {
    db::with_conn(|conn| repository::document_version::set_pinned(conn, version_id, pinned))
}

pub async fn document_history_restore(version_id: i64) -> Result<(), AppError> {
    db::with_conn(|conn| repository::document_version::restore(conn, version_id))
}
