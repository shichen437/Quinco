#[derive(Debug, Clone)]
pub struct SpaceCheckupStats {
    pub orphan_documents: i64,
    pub orphan_tags: i64,
    pub empty_documents: i64,
    pub untitled_documents: i64,
}
