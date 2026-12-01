use std::fmt;

#[derive(Debug, Clone)]
pub struct AppError {
    pub code: String,
    pub message: String,
}

impl AppError {
    pub fn new(code: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
        }
    }

    pub fn not_found(message: impl Into<String>) -> Self {
        Self::new("not_found", message)
    }

    pub fn already_exists(message: impl Into<String>) -> Self {
        Self::new("already_exists", message)
    }

    pub fn invalid(message: impl Into<String>) -> Self {
        Self::new("invalid", message)
    }

    pub fn db(message: impl Into<String>) -> Self {
        Self::new("database", message)
    }

    pub fn settings(message: impl Into<String>) -> Self {
        Self::new("settings", message)
    }

    pub fn no_current_workspace() -> Self {
        Self::new(
            "no_current_workspace",
            "尚未选择工作空间，请先新建或切换工作空间",
        )
    }
}

impl fmt::Display for AppError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for AppError {}

impl From<rusqlite::Error> for AppError {
    fn from(err: rusqlite::Error) -> Self {
        let message = err.to_string();
        if message.contains("UNIQUE constraint failed") {
            Self::already_exists(message)
        } else {
            Self::db(message)
        }
    }
}

pub type AppResult<T> = Result<T, AppError>;
