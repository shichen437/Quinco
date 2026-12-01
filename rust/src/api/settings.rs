use crate::common::error::AppError;
use crate::common::settings::{self, AppSettings, AppTheme};

pub async fn settings_load() -> Result<AppSettings, AppError> {
    settings::load()
}

pub async fn settings_set_theme(theme: AppTheme) -> Result<AppSettings, AppError> {
    let mut current = settings::load()?;
    current.theme = theme;
    settings::save(&current)?;
    Ok(current)
}
