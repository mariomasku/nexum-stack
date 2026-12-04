use std::{fmt, fs, net::Ipv4Addr, path::Path, sync::Arc, time::Duration};
use serde::{Deserialize, Serialize};
use tokio::{sync::oneshot, task::JoinHandle};
use unftp_core::auth::{AuthenticationError, Authenticator, Credentials, Principal};
use unftp_sbe_fs::Filesystem;
use crate::model::{EngineError, Result};
use super::provision;

pub(super) const VERSION: &str = "libunftp-0.25.1";
pub(super) const PORT: u16 = 2121;

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Account { username: String, password: String }

impl fmt::Debug for Account {
    fn fmt(&self, out: &mut fmt::Formatter<'_>) -> fmt::Result { out.write_str("PrivateFtpAccount") }
}

#[async_trait::async_trait]
impl Authenticator for Account {
    async fn authenticate(&self, username: &str, credentials: &Credentials) -> std::result::Result<Principal, AuthenticationError> {
        if credentials.source_ip == Ipv4Addr::LOCALHOST && username == self.username
            && credentials.password.as_deref() == Some(self.password.as_str()) {
            Ok(Principal { username: username.into() })
        } else {
            Err(AuthenticationError::BadPassword)
        }
    }
}

fn account(stack: &Path) -> Result<Option<Account>> {
    let directory = stack.join("ftp");
    let metadata = match fs::symlink_metadata(&directory) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(error.into()),
    };
    if !metadata.is_dir() || provision::is_reparse(&metadata) {
        return Err(EngineError::new("invalidComponent", "La carpeta FTP no es válida."));
    }
    let path = directory.join("credentials.json");
    let metadata = fs::symlink_metadata(&path)?;
    if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() > 4096 {
        return Err(EngineError::new("invalidComponent", "Las credenciales FTP no son válidas."));
    }
    let value: Account = serde_json::from_slice(&fs::read(path)?)
        .map_err(|_| EngineError::new("invalidComponent", "Las credenciales FTP no son válidas."))?;
    if value.username != "nexum" || value.password.len() != 64 || !value.password.bytes().all(|byte| byte.is_ascii_hexdigit()) {
        return Err(EngineError::new("invalidComponent", "Las credenciales FTP no son válidas."));
    }
    Ok(Some(value))
}

pub(super) fn installed(stack: &Path) -> Result<bool> { Ok(account(stack)?.is_some()) }

pub(super) fn install(stack: &Path) -> Result<()> {
    provision::require_acl_support(stack)?;
    let destination = stack.join("ftp");
    match fs::symlink_metadata(&destination) {
        Ok(_) => return Err(EngineError::new("componentExists", "La carpeta FTP ya está ocupada.")),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
        Err(error) => return Err(error.into()),
    }
    let work = stack.join(format!(".install-ftp-{}", uuid::Uuid::new_v4().simple()));
    provision::private_directory(&work)?;
    let result = (|| {
        let value = Account { username: "nexum".into(),
            password: format!("{}{}", uuid::Uuid::new_v4().simple(), uuid::Uuid::new_v4().simple()) };
        fs::write(work.join("credentials.json"), serde_json::to_vec_pretty(&value)
            .map_err(|_| EngineError::new("configuration", "No se pudo crear la cuenta FTP."))?)?;
        fs::rename(&work, destination)?;
        Ok(())
    })();
    if result.is_err() { let _ = fs::remove_dir_all(&work); }
    result
}

pub(super) struct Running {
    pub stack_id: String,
    handle: JoinHandle<Result<()>>,
    stop: Option<oneshot::Sender<()>>,
}

impl Running {
    pub fn active(&self) -> bool { !self.handle.is_finished() }

    pub async fn start(stack: &Path, stack_id: &str) -> Result<Self> {
        let account = account(stack)?.ok_or_else(|| EngineError::new("componentMissing", "Instala FTP desde Componentes."))?;
        let root = stack.join("htdocs");
        let metadata = fs::symlink_metadata(&root)?;
        if !metadata.is_dir() || provision::is_reparse(&metadata) {
            return Err(EngineError::new("invalidComponent", "La raíz FTP no es válida."));
        }
        std::net::TcpListener::bind((Ipv4Addr::LOCALHOST, PORT))
            .map_err(|_| EngineError::new("portUnavailable", "El puerto FTP 2121 está ocupado."))?;
        Filesystem::new(root.clone())
            .map_err(|_| EngineError::new("configuration", "No se pudo abrir la raíz FTP."))?;
        let (stop, receiver) = oneshot::channel();
        let server = libunftp::ServerBuilder::with_authenticator(
            Box::new(move || Filesystem::new(root.clone()).expect("La raíz privada FTP dejó de estar disponible.")), Arc::new(account))
            .logger(slog::Logger::root(slog::Discard, slog::o!()))
            .passive_host(Ipv4Addr::LOCALHOST)
            .passive_ports(50000..=50009)
            .idle_session_timeout(120)
            .shutdown_indicator(async {
                let _ = receiver.await;
                libunftp::options::Shutdown::new().grace_period(Duration::from_secs(10))
            })
            .build().map_err(|_| EngineError::new("configuration", "No se pudo configurar FTP."))?;
        let handle = tokio::spawn(async move {
            server.listen(format!("127.0.0.1:{PORT}")).await
                .map_err(|_| EngineError::new("ftpService", "El servidor FTP terminó con un error."))
        });
        let running = Self { stack_id: stack_id.into(), handle, stop: Some(stop) };
        tokio::time::sleep(Duration::from_millis(300)).await;
        if !running.active() {
            return Err(EngineError::new("ftpService", "FTP terminó al arrancar."));
        }
        Ok(running)
    }

    pub async fn shutdown(&mut self) -> Result<()> {
        if let Some(stop) = self.stop.take() { let _ = stop.send(()); }
        tokio::time::timeout(Duration::from_secs(15), &mut self.handle).await
            .map_err(|_| EngineError::new("shutdownTimeout", "FTP sigue cerrando conexiones."))?
            .map_err(|_| EngineError::new("ftpService", "La tarea FTP terminó con un error."))?
    }
}

impl Drop for Running {
    fn drop(&mut self) {
        if let Some(stop) = self.stop.take() { let _ = stop.send(()); }
    }
}
