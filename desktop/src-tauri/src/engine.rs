use std::{future::Future, path::PathBuf, pin::Pin};
use tokio::process::Command;
use crate::model::*;

#[cfg(unix)]
mod unix;
#[cfg(windows)]
pub mod windows;

pub type EngineFuture<'a, T> = Pin<Box<dyn Future<Output = Result<T>> + Send + 'a>>;

// Domain interface: the UI never supplies an executable or a shell expression.
pub trait Engine: Send + Sync {
    fn diagnose(&self) -> EngineFuture<'_, Diagnostic>;
    fn query(&self, query: Query) -> EngineFuture<'_, QueryResult>;
    fn task_command(&self, operation: Operation, bridge: PathBuf) -> Result<Command>;
    fn shutdown(&self) -> EngineFuture<'_, ()> { Box::pin(async { Ok(()) }) }
    #[cfg(windows)]
    fn execute_native(&self, operation: Operation) -> EngineFuture<'_, String>;
}

pub fn current() -> Box<dyn Engine> {
    #[cfg(windows)]
    { Box::new(windows::WindowsEngine::new()) }
    #[cfg(unix)]
    { Box::new(unix::UnixEngine) }
}

pub fn capabilities(connected: bool, native: bool) -> Vec<Capability> {
    ["projects", "versions", "databases", "services", "hosts", "docker", "node",
     "nginx", "github", "mail", "tunnel", "cleanup", "components"].into_iter().map(|id| {
        Capability {
            id: id.into(),
            status: if native || !connected { "pending" } else { "connected" }.into(),
            reason: if native {
                "Motor Windows nativo en migración; consultar matriz de paridad.".into()
            } else if !connected {
                "Instala el motor Nexum de este sistema para conectar esta sección.".into()
            } else {
                "Consulta conectada al motor existente. Migración de acciones aún parcial.".into()
            },
        }
    }).collect()
}

pub fn identifier(value: &str) -> Result<&str> {
    if value.is_empty() || value.len() > 200 || value.starts_with('-')
        || !value.chars().all(|c| c.is_alphanumeric() || "_.-".contains(c))
        || value == "." || value == ".." {
        return Err(EngineError::new("invalidParameter", "Identificador no válido."));
    }
    Ok(value)
}

pub fn database_name(value: &str) -> Result<&str> {
    if value.len() > 64 || !value.is_ascii() {
        return Err(EngineError::new("invalidParameter", "Nombre de base de datos no válido."));
    }
    identifier(value)
}

pub fn project_name(value: &str) -> Result<&str> {
    if value.is_empty() || value.len() > 255 || value.starts_with('-')
        || matches!(value, "." | "..")
        || value.chars().any(|c| c.is_control() || matches!(c, '/' | '\\' | '|')) {
        return Err(EngineError::new("invalidParameter", "Nombre de carpeta de proyecto no válido."));
    }
    Ok(value)
}

pub fn php_release(value: &str) -> Result<&str> {
    let segments: Vec<_> = value.split('.').collect();
    if value.len() > 32 || !(2..=3).contains(&segments.len())
        || segments.iter().any(|segment| segment.is_empty()
            || !segment.bytes().all(|byte| byte.is_ascii_digit())
            || segment.parse::<u32>().is_err()) {
        return Err(EngineError::new("invalidParameter", "Versión PHP no válida; indica rama o parche numérico."));
    }
    Ok(value)
}
