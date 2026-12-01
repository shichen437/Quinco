pub mod db;
pub mod error;
pub mod migration;
pub mod settings;

pub fn now() -> String {
    chrono::Local::now().format("%Y-%m-%d %H:%M:%S").to_string()
}
