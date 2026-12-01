#[derive(Debug, Clone)]
pub struct GraphNode {
    pub id: String,
    pub title: Option<String>,
    pub emoji: Option<String>,
    pub is_favorite: bool,
    pub is_lock: bool,
}

#[derive(Debug, Clone)]
pub struct GraphEdge {
    pub source: String,
    pub target: Option<String>,
}

#[derive(Debug, Clone)]
pub struct GraphData {
    pub nodes: Vec<GraphNode>,
    pub edges: Vec<GraphEdge>,
}
