use std::fs;
use std::io::ErrorKind;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};

use crate::common::db;
use crate::common::error::{AppError, AppResult};

const SETTINGS_FILE_NAME: &str = "quinco_settings.json";

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AppSettings {
    #[serde(default = "default_theme")]
    pub theme: AppTheme,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AppTheme {
    System,
    Light,
    Dark,
}

fn default_theme() -> AppTheme {
    AppTheme::System
}

impl Default for AppSettings {
    fn default() -> Self {
        Self {
            theme: default_theme(),
        }
    }
}

pub fn settings_path() -> PathBuf {
    PathBuf::from(db::database_path()).with_file_name(SETTINGS_FILE_NAME)
}

pub fn load() -> AppResult<AppSettings> {
    let path = settings_path();
    let text = match fs::read_to_string(&path) {
        Ok(text) => text,
        Err(err) if err.kind() == ErrorKind::NotFound => return Ok(AppSettings::default()),
        Err(err) => {
            return Err(AppError::settings(format!(
                "无法读取设置文件 {}: {err}",
                path.display()
            )));
        }
    };
    serde_json::from_str(&text).map_err(|err| {
        AppError::settings(format!(
            "设置文件 {} 内容无法解析: {err}",
            path.display()
        ))
    })
}

pub fn save(settings: &AppSettings) -> AppResult<()> {
    let path = settings_path();
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(|err| {
            AppError::settings(format!(
                "无法创建设置文件目录 {}: {err}",
                parent.display()
            ))
        })?;
    }
    let text = serde_json::to_string_pretty(settings)
        .map_err(|err| AppError::settings(format!("设置序列化失败: {err}")))?;
    fs::write(&path, text).map_err(|err| {
        AppError::settings(format!("无法写入设置文件 {}: {err}", path.display()))
    })?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn settings_roundtrip_with_default_fallback() {
        let dir = std::env::temp_dir().join(format!("quinco-settings-test-{}", std::process::id()));
        let db_path = dir.join("quinco.db");
        std::fs::create_dir_all(&dir).expect("create temp dir");
        db::set_db_path(db_path.to_str().expect("utf8 path")).expect("set db path");

        let default = load().expect("load default");
        assert_eq!(default.theme, AppTheme::System);

        let path = settings_path();
        assert_eq!(path, dir.join("quinco_settings.json"));
        save(&AppSettings {
            theme: AppTheme::Dark,
        })
        .expect("save settings");
        let loaded = load().expect("load saved");
        assert_eq!(loaded.theme, AppTheme::Dark);

        std::fs::remove_dir_all(&dir).ok();
    }
}
