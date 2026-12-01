
use std::env;
use std::fs;
use std::path::Path;

fn main() {
    let manifest_dir = env::var("CARGO_MANIFEST_DIR").expect("CARGO_MANIFEST_DIR is set by cargo");
    let migrations_dir = Path::new(&manifest_dir).join("migrations");
    println!("cargo:rerun-if-changed={}", migrations_dir.display());

    let mut paths: Vec<_> = fs::read_dir(&migrations_dir)
        .map(|entries| {
            entries
                .filter_map(|entry| entry.ok().map(|e| e.path()))
                .filter(|path| {
                    path.is_file()
                        && path
                            .file_name()
                            .and_then(|name| name.to_str())
                            .map(|name| name.ends_with(".up.sql"))
                            .unwrap_or(false)
                })
                .collect()
        })
        .unwrap_or_default();
    paths.sort();

    let mut code = String::from("pub static MIGRATIONS: &[(&str, &str)] = &[\n");
    for path in &paths {
        let version = path
            .file_name()
            .and_then(|name| name.to_str())
            .unwrap_or_default()
            .trim_end_matches(".up.sql")
            .to_string();
        code.push_str(&format!(
            "    ({:?}, include_str!({:?})),\n",
            version,
            path.to_string_lossy()
        ));
    }
    code.push_str("];\n");

    let out_file =
        Path::new(&env::var("OUT_DIR").expect("OUT_DIR is set by cargo")).join("migrations_gen.rs");
    fs::write(out_file, code).expect("failed to write generated migration list");
}
