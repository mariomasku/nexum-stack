use std::{collections::BTreeMap, path::{Path, PathBuf}};
use serde::{Deserialize, Serialize};
use tokio::{process::{Child, Command}, sync::Mutex, time::{sleep, Duration, Instant}};
use super::{Engine, EngineFuture, capabilities, identifier, project_name};
use crate::{model::*, process};

// Stack metadata is local configuration, not a remote executable command.
// Download/provisioning is deliberately separate from supervising installed stacks.
#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Stack {
    id: String,
    php: String,
    apache: String,
    mariadb: String,
}

struct Running {
    child: Child,
    _tree: process::TreeGuard,
    stack: Stack,
}

#[derive(Default)]
struct Runtime { processes: BTreeMap<String, Running> }

pub struct WindowsEngine {
    root: PathBuf,
    runtime: Mutex<Runtime>,
}

impl WindowsEngine {
    pub fn new() -> Self {
        let root = std::env::var_os("LOCALAPPDATA").map(PathBuf::from)
            .filter(|path| path.is_absolute()).map(|path| path.join("Nexum")).unwrap_or_default();
        Self { root, runtime: Mutex::new(Runtime::default()) }
    }

    fn stacks(&self) -> Result<Vec<Stack>> {
        if !self.root.is_absolute() {
            return Err(EngineError::new("environment", "No se encuentra LOCALAPPDATA de este usuario."));
        }
        let directory = self.root.join("stacks");
        if !directory.exists() { return Ok(Vec::new()); }
        let mut stacks = Vec::new();
        for entry in std::fs::read_dir(directory)? {
            let entry = entry?;
            if !entry.file_type()?.is_dir() { continue; }
            let path = entry.path().join("stack.json");
            if !path.is_file() { continue; }
            let metadata: Stack = serde_json::from_slice(&std::fs::read(path)?)
                .map_err(|_| EngineError::new("invalidStack", "stack.json no válido."))?;
            identifier(&metadata.id)?;
            if entry.file_name().to_string_lossy() != metadata.id {
                return Err(EngineError::new("invalidStack", "Identificador de pila y carpeta no coinciden."));
            }
            stacks.push(metadata);
        }
        stacks.sort_by(|a, b| a.id.cmp(&b.id));
        Ok(stacks)
    }

    fn active(&self) -> Result<Option<Stack>> {
        let active = match std::fs::read_to_string(self.root.join("active")) {
            Ok(value) => value.trim().to_owned(),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(None),
            Err(error) => return Err(error.into()),
        };
        self.stacks()?.into_iter().find(|stack| stack.id == active).map(Some)
            .ok_or_else(|| EngineError::new("invalidStack", "La pila activa ya no está instalada."))
    }

    fn stack_root(&self, stack: &Stack) -> PathBuf { self.root.join("stacks").join(&stack.id) }

    fn binary(&self, stack: &Stack, service: &str) -> Result<PathBuf> {
        let relative = match service {
            "apache" => "apache/bin/httpd.exe",
            "mariadb" => "mariadb/bin/mariadbd.exe",
            _ => return Err(EngineError::new("notImplemented", "FTP nativo pendiente de migración.")),
        };
        let path = self.stack_root(stack).join(relative);
        if !path.is_file() {
            return Err(EngineError::new("componentMissing", format!("Falta {}.", path.display())));
        }
        Ok(path)
    }

    fn command(binary: &Path) -> Command {
        let mut command = Command::new(binary);
        command.env_remove("PHPRC").env_remove("PHP_INI_SCAN_DIR")
            .env_remove("MYSQL_HOME").env_remove("MARIADB_HOME");
        command
    }

    async fn stop(&self, runtime: &mut Runtime, service: &str, stack: &Stack) -> Result<()> {
        let Some(running) = runtime.processes.get_mut(service) else { return Ok(()); };
        if running.child.try_wait()?.is_some() {
            runtime.processes.remove(service);
            return Ok(());
        }
        let directory = self.stack_root(stack);
        let mut command = if service == "apache" {
            let mut command = Self::command(&self.binary(stack, service)?);
            command.arg("-f").arg(directory.join("conf/httpd.conf")).args(["-k", "shutdown"]);
            command
        } else {
            let mut command = Self::command(&directory.join("mariadb/bin/mariadb-admin.exe"));
            command.arg(format!("--defaults-file={}", directory.join("conf/client.ini").display()))
                .arg("shutdown");
            command
        };
        command.current_dir(&directory);
        let result = process::capture(command, 15).await?;
        if result.code != 0 {
            return Err(EngineError::new("shutdownFailed", "No se pudo solicitar la parada segura. Revisa configuración y credenciales locales."));
        }
        let deadline = Instant::now() + Duration::from_secs(90);
        while running.child.try_wait()?.is_none() {
            if Instant::now() >= deadline {
                return Err(EngineError::new("shutdownTimeout", "El servicio sigue cerrándose; no se ha forzado su parada."));
            }
            sleep(Duration::from_millis(150)).await;
        }
        runtime.processes.remove(service);
        Ok(())
    }

    async fn start(&self, runtime: &mut Runtime, service: &str, stack: &Stack) -> Result<()> {
        if let Some(running) = runtime.processes.get_mut(service) {
            if running.child.try_wait()?.is_none() { return Ok(()); }
        }
        runtime.processes.remove(service);
        let directory = self.stack_root(stack);
        let config = directory.join(if service == "apache" { "conf/httpd.conf" } else { "conf/my.ini" });
        if !config.is_file() {
            return Err(EngineError::new("configurationMissing", format!("Falta {}.", config.display())));
        }
        let mut command = Self::command(&self.binary(stack, service)?);
        if service == "apache" { command.arg("-f").arg(config); }
        else { command.arg(format!("--defaults-file={}", config.display())).arg("--console"); }
        process::configure(&mut command);
        std::fs::create_dir_all(directory.join("logs"))?;
        let log = std::fs::OpenOptions::new().create(true).append(true)
            .open(directory.join("logs").join(format!("{service}.log")))?;
        command.current_dir(directory).stdin(std::process::Stdio::null())
            .stdout(log.try_clone()?).stderr(log);
        let mut child = command.spawn()?;
        let tree = process::TreeGuard::new(&child)?;
        sleep(Duration::from_millis(400)).await;
        if let Some(status) = child.try_wait()? {
            return Err(EngineError::new("serviceExited", format!("{service} terminó al arrancar ({status}). Revisa su registro.")));
        }
        runtime.processes.insert(service.into(), Running { child, _tree: tree, stack: stack.clone() });
        Ok(())
    }

    async fn records(&self, query: Query) -> Result<QueryResult> {
        let stacks = self.stacks()?;
        let active = self.active()?;
        let mut runtime = self.runtime.lock().await;
        let mut records = Vec::new();
        let mut notices = Vec::new();
        match query {
            Query::Overview | Query::Versions | Query::Mail => {
                records.push(Record { kind: "M".into(), fields: vec!["Nexum Dev Stack".into(), env!("CARGO_PKG_VERSION").into(), "native-windows-preview".into()] });
                let running = match runtime.processes.get_mut("apache") {
                    Some(process) => process.child.try_wait()?.is_none(), None => false,
                };
                records.push(Record { kind: "A".into(), fields: vec![active.as_ref().map(|s| s.id.clone()).unwrap_or_default(), if running { "1" } else { "0" }.into()] });
                for stack in stacks {
                    records.push(Record { kind: "V".into(), fields: vec![stack.id, stack.php, stack.apache, stack.mariadb,
                        "".into(), "".into(), "".into(), "nativa".into()] });
                }
                if records.len() == 2 { notices.push("No hay pilas nativas instaladas. Instalador y catálogo Windows pendientes.".into()); }
            }
            Query::Services => {
                for service in ["apache", "mariadb"] {
                    let running = match runtime.processes.get_mut(service) {
                        Some(process) => process.child.try_wait()?.is_none(), None => false,
                    };
                    records.push(Record { kind: "S".into(), fields: vec![service.into(), if running { "1" } else { "0" }.into(), "Según configuración local".into(), "Sin verificar".into()] });
                }
            }
            Query::Projects => {
                let root = self.root.join("projects");
                if root.is_dir() {
                    for entry in std::fs::read_dir(root)? {
                        let entry = entry?;
                        if !entry.file_type()?.is_dir() { continue; }
                        let name = entry.file_name().to_string_lossy().to_string();
                        if project_name(&name).is_err() { continue; }
                        let kind = if entry.path().join("wp-config.php").is_file() { "wp" }
                            else if entry.path().join("app/config/parameters.php").is_file() { "ps" } else { "" };
                        records.push(Record { kind: "P".into(), fields: vec![name, "".into(), "".into(), kind.into()] });
                    }
                }
            }
            _ => return Err(EngineError::new("notImplemented", "Esta función del motor Windows nativo sigue pendiente de migración.")),
        }
        Ok(QueryResult { sections: vec![Section { name: format!("{query:?}"), exit_code: 0, records, notices }] })
    }
}

impl Engine for WindowsEngine {
    fn diagnose(&self) -> EngineFuture<'_, Diagnostic> {
        Box::pin(async {
            let stacks = self.stacks()?;
            let mut available = capabilities(false, true);
            for capability in &mut available {
                if matches!(capability.id.as_str(), "versions" | "projects" | "services") {
                    capability.status = "partial".into();
                    capability.reason = "Lectura nativa disponible; provisión de pilas y paridad pendientes.".into();
                }
            }
            Ok(Diagnostic {
                platform: "windows".into(), architecture: std::env::consts::ARCH.into(),
                engine_path: Some(self.root.display().to_string()),
                engine_version: Some("native-preview-1".into()),
                app_version: env!("CARGO_PKG_VERSION").into(), ready: true,
                capabilities: available,
                notices: vec![format!("Motor nativo sin WSL. {} pilas registradas. Instalador automático pendiente.", stacks.len())],
            })
        })
    }

    fn query(&self, query: Query) -> EngineFuture<'_, QueryResult> {
        Box::pin(self.records(query))
    }

    fn shutdown(&self) -> EngineFuture<'_, ()> {
        Box::pin(async {
            let mut runtime = self.runtime.lock().await;
            for service in ["apache", "mariadb"] {
                if let Some(stack) = runtime.processes.get(service).map(|process| process.stack.clone()) {
                    self.stop(&mut runtime, service, &stack).await?;
                }
            }
            Ok(())
        })
    }

    fn task_command(&self, _operation: Operation, _bridge: PathBuf) -> Result<Command> {
        Err(EngineError::new("nativeOnly", "Windows utiliza operaciones Rust nativas."))
    }

    fn execute_native(&self, operation: Operation) -> EngineFuture<'_, String> {
        Box::pin(async move {
            let mut runtime = self.runtime.lock().await;
            match operation {
                Operation::Activate { version } => {
                    identifier(&version)?;
                    if !self.stacks()?.iter().any(|stack| stack.id == version) {
                        return Err(EngineError::new("stackMissing", "La versión no está instalada."));
                    }
                    if let Some(stack) = self.active()? {
                        for service in ["apache", "mariadb"] { self.stop(&mut runtime, service, &stack).await?; }
                    }
                    std::fs::create_dir_all(&self.root)?;
                    std::fs::write(self.root.join("active"), version)?;
                }
                Operation::Service { service, action } => {
                    let stack = self.active()?.ok_or_else(|| EngineError::new("noActiveStack", "Selecciona una versión instalada."))?;
                    if matches!(action, ServiceAction::Stop | ServiceAction::Restart) { self.stop(&mut runtime, service.key(), &stack).await?; }
                    if matches!(action, ServiceAction::Start | ServiceAction::Restart) { self.start(&mut runtime, service.key(), &stack).await?; }
                }
                Operation::Stack { action } => {
                    let stack = self.active()?.ok_or_else(|| EngineError::new("noActiveStack", "Selecciona una versión instalada."))?;
                    if matches!(action, StackAction::Stop | StackAction::Restart) {
                        for service in ["apache", "mariadb"] { self.stop(&mut runtime, service, &stack).await?; }
                    }
                    if matches!(action, StackAction::Start | StackAction::Restart) {
                        let maria_was_running = match runtime.processes.get_mut("mariadb") {
                            Some(process) => process.child.try_wait()?.is_none(), None => false,
                        };
                        self.start(&mut runtime, "mariadb", &stack).await?;
                        if let Err(error) = self.start(&mut runtime, "apache", &stack).await {
                            if !maria_was_running { let _ = self.stop(&mut runtime, "mariadb", &stack).await; }
                            return Err(error);
                        }
                    }
                }
                _ => return Err(EngineError::new("notImplemented", "Operación nativa pendiente de migración; no se ha modificado el entorno.")),
            }
            Ok("Operación nativa terminada.".into())
        })
    }
}
