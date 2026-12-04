use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct EngineError {
    pub code: String,
    pub message: String,
}

impl EngineError {
    pub fn new(code: &str, message: impl Into<String>) -> Self {
        Self { code: code.into(), message: message.into() }
    }
}

impl From<std::io::Error> for EngineError {
    fn from(error: std::io::Error) -> Self {
        Self::new("io", error.to_string())
    }
}

pub type Result<T> = std::result::Result<T, EngineError>;

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Query {
    Overview, Projects, Versions, Databases, Services, Hosts, Docker,
    DockerConnection, Node, Nginx, Github, Mail, Tunnel, Cleanup, Components,
    VersionCatalog, VersionDates, NativeStackCatalog,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Record {
    pub kind: String,
    pub fields: Vec<String>,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Section {
    pub name: String,
    pub exit_code: i32,
    pub records: Vec<Record>,
    pub notices: Vec<String>,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct QueryResult {
    pub sections: Vec<Section>,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Capability {
    pub id: String,
    pub status: String,
    pub reason: String,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Diagnostic {
    pub platform: String,
    pub architecture: String,
    pub engine_path: Option<String>,
    pub engine_version: Option<String>,
    pub app_version: String,
    pub ready: bool,
    pub capabilities: Vec<Capability>,
    pub notices: Vec<String>,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(tag = "type", rename_all = "camelCase", deny_unknown_fields)]
pub enum Operation {
    Stack { action: StackAction },
    Activate { version: String },
    InstallVersions { php: Vec<String>, xampp: Vec<String> },
    InstallNativeStack { id: String },
    InstallPhpMyAdmin { version: String },
    InstallPerl { version: String },
    InstallFtp { version: String },
    UpdateVersion { version: String },
    Service { service: Service, action: ServiceAction },
    LoadProject { folder: String, database: String, version: String },
    UnloadProject,
    ClearCache { folder: String },
    CreateDatabase { name: String },
    BackupDatabase { version: String, name: String },
    ExportDatabase { version: String, name: String, path: String },
    CopyDatabase { version: String, name: String, target: String },
    MarkDatabase { version: String, name: String, marked: bool },
    DeleteDatabase { version: String, name: String, confirmation: String },
    ImportDatabase { version: String, name: String, path: String, #[serde(default)] folder: Option<String> },
    RecoverDatabase { version: String, backup: String, restore: bool },
    Mail { enabled: bool },
    CloseTunnel,
}

#[derive(Debug, Clone, Copy, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum StackAction { Start, Stop, Restart }

#[derive(Debug, Clone, Copy, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum ServiceAction { Start, Stop, Restart }

#[derive(Debug, Clone, Copy, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Service { Apache, Mariadb, Ftp }

impl Service {
    pub fn key(self) -> &'static str {
        match self { Self::Apache => "apache", Self::Mariadb => "mariadb", Self::Ftp => "ftp" }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TaskEvent {
    #[serde(default)]
    pub id: String,
    pub state: String,
    pub message: String,
    pub progress: Option<f64>,
    pub exit_code: Option<i32>,
}
