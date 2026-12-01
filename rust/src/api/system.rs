use crate::common::db;
use crate::common::error::AppError;

pub async fn init_db_path(path: String) -> Result<(), AppError> {
    db::set_db_path(&path)
}

pub async fn database_path() -> String {
    db::database_path()
}

#[must_use]
pub fn app_version() -> String {
    env!("CARGO_PKG_VERSION").to_owned()
}
