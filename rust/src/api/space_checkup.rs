use crate::common::db;
use crate::common::error::AppError;
use crate::domain::space_checkup::SpaceCheckupStats;

pub async fn space_checkup(wid: Option<i64>) -> Result<SpaceCheckupStats, AppError> {
    db::with_conn(|conn| crate::repository::document::space_checkup(conn, wid))
}
