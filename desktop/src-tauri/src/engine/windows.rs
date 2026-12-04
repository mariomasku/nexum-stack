use std::{collections::BTreeMap, net::{Ipv4Addr, SocketAddr, TcpListener, TcpStream}, path::{Path, PathBuf}};
use serde::{Deserialize, Serialize};
use tokio::{process::{Child, Command}, sync::Mutex, time::{sleep, Duration, Instant}};
use super::{Engine, EngineFuture, capabilities, identifier, project_name};
use crate::{model::*, process};

mod provision;
mod ftp;
mod databases;
mod dump;
mod project_links;

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Stack {
    id: String,
    php: String,
    apache: String,
    mariadb: String,
    #[serde(default)]
    managed: bool,
}

struct Running {
    child: Child,
    _tree: process::TreeGuard,
    stack: Stack,
}

#[derive(Default)]
struct Runtime {
    processes: BTreeMap<String, Running>,
    ftp: Option<ftp::Running>,
}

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
        let directory = provision::stack_directory(&self.root, false)?;
        if !directory.exists() { return Ok(Vec::new()); }
        let mut stacks = Vec::new();
        for entry in std::fs::read_dir(directory)? {
            let entry = entry?;
            if entry.file_name().to_string_lossy().starts_with(".install-") { continue; }
            let folder = std::fs::symlink_metadata(entry.path())?;
            if !folder.is_dir() || provision::is_reparse(&folder) { continue; }
            let path = entry.path().join("stack.json");
            match std::fs::symlink_metadata(&path) {
                Ok(metadata) if metadata.is_file() && !provision::is_reparse(&metadata) => {}
                Ok(_) => continue,
                Err(error) if error.kind() == std::io::ErrorKind::NotFound => continue,
                Err(error) => return Err(error.into()),
            }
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

    fn database_stack(&self, runtime: &mut Runtime) -> Result<Stack> {
        let stack = self.active()?.filter(|stack| stack.managed)
            .ok_or_else(|| EngineError::new("unsupportedStack", "Selecciona una pila gestionada por Nexum para consultar sus bases."))?;
        let running = match runtime.processes.get_mut("mariadb") {
            Some(running) if running.stack.id == stack.id => running.child.try_wait()?.is_none(),
            _ => false,
        };
        if !running {
            return Err(EngineError::new("databaseStopped", "Arranca MariaDB de la pila activa para trabajar con sus bases."));
        }
        Ok(stack)
    }

    fn phpmyadmin_version(&self, stack: &Stack) -> Result<Option<String>> {
        if stack.managed { provision::phpmyadmin_version(&self.stack_root(stack)) } else { Ok(None) }
    }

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
            .env_remove("MYSQL_HOME").env_remove("MARIADB_HOME").env_remove("MYSQL_PWD")
            .env_remove("PERL5OPT").env_remove("PERL5LIB").env_remove("PERLLIB").env_remove("PERL_LOCAL_LIB_ROOT");
        command
    }

    fn apache_command(directory: &Path) -> Command {
        let mut command = Self::command(&directory.join("apache/bin/httpd.exe"));
        command.current_dir(directory).arg("-f").arg(directory.join("conf/httpd.conf"));
        // Module dependencies and PHP extensions can load DLLs from PHP's own directory.
        let path = std::env::var_os("PATH").unwrap_or_default();
        if let Ok(path) = std::env::join_paths(std::iter::once(directory.join("php")).chain(std::env::split_paths(&path))) {
            command.env("PATH", path);
        }
        command
    }

    async fn stop(&self, runtime: &mut Runtime, service: &str, stack: &Stack) -> Result<()> {
        if service == "ftp" {
            if let Some(mut running) = runtime.ftp.take() {
                let result = running.shutdown().await;
                if running.active() { runtime.ftp = Some(running); }
                return result;
            }
            return Ok(());
        }
        let Some(running) = runtime.processes.get_mut(service) else { return Ok(()); };
        if running.child.try_wait()?.is_some() {
            runtime.processes.remove(service);
            return Ok(());
        }
        if service == "apache" {
            signal_apache_shutdown(&running.child)?;
        } else {
            let directory = self.stack_root(stack);
            let mut command = Self::command(&directory.join("mariadb/bin/mariadb-admin.exe"));
            command.arg(format!("--defaults-file={}", directory.join("conf/client.ini").display()))
                .arg("shutdown").current_dir(&directory);
            if process::capture(command, 15).await?.code != 0 {
                return Err(EngineError::new("shutdownFailed", "No se pudo solicitar la parada segura de MariaDB. Revisa configuración y credenciales locales."));
            }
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
        if service == "ftp" {
            if !stack.managed { return Err(EngineError::new("unsupportedStack", "FTP requiere una pila gestionada por Nexum.")); }
            if runtime.ftp.as_ref().is_some_and(|running| running.active() && running.stack_id == stack.id) { return Ok(()); }
            if runtime.ftp.as_ref().is_some_and(|running| running.active()) {
                return Err(EngineError::new("serviceRunning", "FTP sigue activo en otra pila."));
            }
            runtime.ftp = Some(ftp::Running::start(&self.stack_root(stack), &stack.id).await?);
            return Ok(());
        }
        if let Some(running) = runtime.processes.get_mut(service) {
            if running.child.try_wait()?.is_none() { return Ok(()); }
        }
        runtime.processes.remove(service);
        let directory = self.stack_root(stack);
        let binary = self.binary(stack, service)?;
        let config = directory.join(if service == "apache" { "conf/httpd.conf" } else { "conf/my.ini" });
        if !config.is_file() {
            return Err(EngineError::new("configurationMissing", format!("Falta {}.", config.display())));
        }
        let port = managed_port(stack, service);
        if let Some(port) = port {
            TcpListener::bind((Ipv4Addr::LOCALHOST, port))
                .map_err(|_| EngineError::new("portUnavailable", format!("El puerto local {port} de {service} no está disponible.")))?;
        }
        let mut command = if service == "apache" {
            let mut command = Self::apache_command(&directory);
            if matches!(self.phpmyadmin_version(stack), Ok(Some(_))) {
                provision::phpmyadmin_options(&mut command, &directory.join(provision::PHPMYADMIN_DIRECTORY))?;
            }
            if stack.managed && provision::perl_version(&directory)?.is_some() && directory.join("perl/httpd.conf").is_file() {
                provision::perl_options(&mut command, &directory.join("perl"))?;
            }
            command
        } else {
            let mut command = Self::command(&binary);
            command.arg(format!("--defaults-file={}", config.display())).arg("--console");
            command
        };
        process::configure(&mut command);
        std::fs::create_dir_all(directory.join("logs"))?;
        let log = std::fs::OpenOptions::new().create(true).append(true)
            .open(directory.join("logs").join(format!("{service}.log")))?;
        command.current_dir(directory).stdin(std::process::Stdio::null())
            .stdout(log.try_clone()?).stderr(log);
        let child = command.spawn()?;
        let tree = process::TreeGuard::new(&child)?;
        runtime.processes.insert(service.into(), Running { child, _tree: tree, stack: stack.clone() });
        let deadline = Instant::now() + Duration::from_secs(30);
        loop {
            sleep(Duration::from_millis(400)).await;
            let Some(running) = runtime.processes.get_mut(service) else {
                return Err(EngineError::new("serviceExited", "El servicio ya no está supervisado."));
            };
            if let Some(status) = running.child.try_wait()? {
                runtime.processes.remove(service);
                return Err(EngineError::new("serviceExited", format!("{service} terminó al arrancar ({status}). Revisa su registro.")));
            }
            let Some(port) = port else { break; };
            if TcpStream::connect_timeout(
                &SocketAddr::from((Ipv4Addr::LOCALHOST, port)), Duration::from_millis(100),
            ).is_ok() { break; }
            if Instant::now() >= deadline {
                return Err(EngineError::new("serviceTimeout", format!("El puerto {port} de {service} sigue sin responder. Revisa su registro y detén el servicio desde la aplicación.")));
            }
        }
        Ok(())
    }

    async fn records(&self, query: Query) -> Result<QueryResult> {
        if matches!(query, Query::NativeStackCatalog) {
            let directory = provision::stack_directory(&self.root, false)?;
            let (record, notice) = provision::records(&directory)?;
            return Ok(QueryResult { sections: vec![Section {
                name: "NativeStackCatalog".into(), exit_code: 0, records: vec![record],
                notices: notice.into_iter().collect(),
            }] });
        }
        let stacks = self.stacks()?;
        let active = self.active()?;
        let mut runtime = self.runtime.lock().await;
        let mut records = Vec::new();
        let mut notices = Vec::new();
        match query {
            Query::Databases => {
                let stack = self.database_stack(&mut runtime)?;
                records = databases::list(&self.stack_root(&stack), &stack.id).await?;
                match databases::marks(&self.stack_root(&stack)) {
                    Ok(marks) => {
                        let marked: Vec<_> = records.iter().filter(|record| marks.contains(&record.fields[1]))
                            .map(|record| Record { kind: "J".into(), fields: vec![stack.id.clone(), record.fields[1].clone()] }).collect();
                        records.extend(marked);
                    }
                    Err(error) => notices.push(format!("No se pudieron consultar las marcas: {}", error.message)),
                }
                let (recoveries, warnings) = databases::recovery_records(&self.stack_root(&stack), &stack.id)?;
                records.extend(recoveries);
                notices.extend(warnings);
                notices.push("Se muestran las bases de la pila activa. Las bases del sistema están protegidas.".into());
            }
            Query::Overview | Query::Versions | Query::Mail => {
                records.push(Record { kind: "M".into(), fields: vec!["Nexum Dev Stack".into(), env!("CARGO_PKG_VERSION").into(), "native-windows-preview".into()] });
                let running = match runtime.processes.get_mut("apache") {
                    Some(process) => process.child.try_wait()?.is_none(), None => false,
                };
                let mut phpmyadmin_url = String::new();
                let active_id = active.as_ref().map(|stack| stack.id.clone()).unwrap_or_default();
                for stack in stacks {
                    let ftp = if stack.managed {
                        match ftp::installed(&self.stack_root(&stack)) {
                            Ok(true) => ftp::VERSION.into(),
                            Ok(false) => String::new(),
                            Err(error) => { notices.push(format!("{}: {}", stack.id, error.message)); String::new() }
                        }
                    } else { String::new() };
                    let perl = if stack.managed {
                        provision::perl_version(&self.stack_root(&stack)).unwrap_or_else(|error| {
                            notices.push(format!("{}: {}", stack.id, error.message));
                            None
                        })
                    } else { None };
                    let pma = self.phpmyadmin_version(&stack).unwrap_or_else(|error| {
                        notices.push(format!("{}: {}", stack.id, error.message));
                        None
                    });
                    if stack.id == active_id && pma.is_some() {
                        phpmyadmin_url = format!("http://127.0.0.1:{}/phpmyadmin/", provision::HTTP_PORT);
                    }
                    records.push(Record { kind: "V".into(), fields: vec![stack.id, stack.php, stack.apache, stack.mariadb,
                        ftp, perl.unwrap_or_default(), pma.unwrap_or_default(), "nativa".into(), "".into(),
                        if stack.managed { "1" } else { "0" }.into()] });
                }
                records.insert(1, Record { kind: "A".into(), fields: vec![active_id, if running { "1" } else { "0" }.into(), phpmyadmin_url] });
                if records.len() == 2 { notices.push("No hay pilas nativas instaladas. Puedes instalar una desde Versiones.".into()); }
            }
            Query::Services => {
                for service in ["apache", "mariadb"] {
                    let running = match runtime.processes.get_mut(service) {
                        Some(process) => process.child.try_wait()?.is_none(), None => false,
                    };
                    let port = active.as_ref().and_then(|stack| managed_port(stack, service));
                    records.push(Record { kind: "S".into(), fields: vec![service.into(), if running { "1" } else { "0" }.into(),
                        port.map(|port| port.to_string()).unwrap_or_else(|| "Según configuración local".into()),
                        if port.is_some() { "127.0.0.1" } else { "Sin verificar" }.into()] });
                }
                if let Some(stack) = &active {
                    if stack.managed && ftp::installed(&self.stack_root(stack))? {
                        let running = runtime.ftp.as_ref().is_some_and(|running| running.active() && running.stack_id == stack.id);
                        records.push(Record { kind: "S".into(), fields: vec!["ftp".into(),
                            if running { "1" } else { "0" }.into(), ftp::PORT.to_string(),
                            "127.0.0.1".into(), "0".into(), "nexum".into()] });
                    }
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
                for stack in stacks.into_iter().filter(|stack| stack.managed) {
                    for (database, folder) in project_links::read(&self.stack_root(&stack))? {
                        if project_links::validate_project(&self.root, &folder).is_ok() {
                            records.push(Record { kind: "V".into(), fields: vec![stack.id.clone(), database, folder] });
                        } else {
                            notices.push(format!("{}: el proyecto asociado {} ya no está disponible.", stack.id, folder));
                        }
                    }
                }
            }
            _ => return Err(EngineError::new("notImplemented", "Esta función del motor Windows nativo sigue pendiente de migración.")),
        }
        Ok(QueryResult { sections: vec![Section { name: format!("{query:?}"), exit_code: 0, records, notices }] })
    }
}

fn signal_apache_shutdown(child: &Child) -> Result<()> {
    use windows_sys::Win32::{
        Foundation::CloseHandle,
        System::Threading::{OpenEventW, SetEvent, EVENT_MODIFY_STATE},
    };
    let pid = child.id().ok_or_else(|| EngineError::new("shutdownFailed", "El proceso propio de Apache ya terminó."))?;
    // The Apache WinNT MPM exposes this event for its parent process.
    // Derive the name from the supervised child handle, never from a PID file.
    let name: Vec<_> = format!("ap{pid}_shutdown").encode_utf16().chain([0]).collect();
    unsafe {
        let event = OpenEventW(EVENT_MODIFY_STATE, 0, name.as_ptr());
        if event.is_null() {
            return Err(EngineError::new("shutdownFailed", format!("No se pudo abrir el evento de parada de Apache: {}.", std::io::Error::last_os_error())));
        }
        let result = SetEvent(event);
        let error = (result == 0).then(std::io::Error::last_os_error);
        CloseHandle(event);
        error.map_or(Ok(()), |error| Err(EngineError::new("shutdownFailed", format!("No se pudo solicitar la parada de Apache: {error}."))))
    }
}

fn managed_port(stack: &Stack, service: &str) -> Option<u16> {
    if !stack.managed { return None; }
    match service {
        "apache" => Some(provision::HTTP_PORT),
        "mariadb" => Some(provision::DB_PORT),
        _ => None,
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
                    capability.reason = "Motor Windows nativo en migración. Consulta la matriz de paridad.".into();
                }
            }
            Ok(Diagnostic {
                platform: "windows".into(), architecture: std::env::consts::ARCH.into(),
                engine_path: Some(self.root.display().to_string()),
                engine_version: Some("native-preview-1".into()),
                app_version: env!("CARGO_PKG_VERSION").into(), ready: true,
                capabilities: available,
                notices: vec![format!("Motor nativo sin WSL. {} pilas registradas.", stacks.len())],
            })
        })
    }

    fn query(&self, query: Query) -> EngineFuture<'_, QueryResult> {
        Box::pin(self.records(query))
    }

    fn shutdown(&self) -> EngineFuture<'_, ()> {
        Box::pin(async {
            let mut runtime = self.runtime.lock().await;
            if let Some(mut running) = runtime.ftp.take() {
                let result = running.shutdown().await;
                if running.active() { runtime.ftp = Some(running); }
                result?;
            }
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
            crate::native_task::checkpoint()?;
            if !matches!(&operation, Operation::InstallNativeStack { .. } | Operation::InstallPhpMyAdmin { .. }
                | Operation::InstallPerl { .. } | Operation::ImportDatabase { .. }) {
                crate::native_task::critical("Aplicando operación nativa. Espera al cierre seguro.")?;
            }
            if let Operation::InstallNativeStack { id } = &operation {
                provision::install(&self.root, id).await?;
                return Ok("Pila instalada. Actívala desde Versiones para iniciar sus servicios.".into());
            }
            let mut runtime = self.runtime.lock().await;
            match operation {
                Operation::ExportDatabase { version, name, path } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    return databases::export(&self.stack_root(&stack), &stack.id, &name, Path::new(&path)).await;
                }
                Operation::CopyDatabase { version, name, target } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    return databases::copy(&self.stack_root(&stack), &stack.id, &name, &target).await;
                }
                Operation::MarkDatabase { version, name, marked } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    return databases::mark(&self.stack_root(&stack), &stack.id, &name, marked).await;
                }
                Operation::DeleteDatabase { version, name, confirmation } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    return databases::delete(&self.stack_root(&stack), &stack.id, &name, &confirmation).await;
                }
                Operation::RecoverDatabase { version, backup, restore } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la recuperación."));
                    }
                    return databases::recover(&self.stack_root(&stack), &stack.id, &backup, restore).await;
                }
                Operation::ImportDatabase { version, name, path, folder } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    if let Some(folder) = &folder {
                        project_links::validate_project(&self.root, folder)?;
                        project_links::read(&self.stack_root(&stack))?;
                    }
                    let result = databases::import(&self.stack_root(&stack), &stack.id, &name, Path::new(&path)).await?;
                    if let Some(folder) = folder {
                        if project_links::assign(&self.root, &self.stack_root(&stack), &name, &folder).is_err() {
                            return Err(EngineError::new("projectLink", format!(
                                "{result} La importación terminó, pero no se pudo guardar su asociación al proyecto.")));
                        }
                    }
                    return Ok(result);
                }
                Operation::BackupDatabase { version, name } => {
                    let stack = self.database_stack(&mut runtime)?;
                    if stack.id != version {
                        return Err(EngineError::new("stackChanged", "La pila activa cambió. Vuelve a seleccionar la base."));
                    }
                    let output = databases::backup(&self.stack_root(&stack), &stack.id, &name).await?;
                    return Ok(format!("Copia SQL completada en {}.", output.display()));
                }
                Operation::CreateDatabase { name } => {
                    let stack = self.database_stack(&mut runtime)?;
                    databases::create(&self.stack_root(&stack), &name).await?;
                    return Ok("Base de datos creada en la pila activa.".into());
                }
                Operation::InstallFtp { version } => {
                    identifier(&version)?;
                    let stack = self.stacks()?.into_iter().find(|stack| stack.id == version && stack.managed)
                        .ok_or_else(|| EngineError::new("unsupportedStack", "FTP requiere una pila gestionada por Nexum."))?;
                    ftp::install(&self.stack_root(&stack))?;
                    return Ok("FTP preparado. Puedes arrancarlo desde Servicios. Credenciales en ftp/credentials.json de esta pila.".into());
                }
                Operation::InstallPerl { version } => {
                    identifier(&version)?;
                    let stack = self.stacks()?.into_iter().find(|stack| stack.id == version && stack.managed)
                        .ok_or_else(|| EngineError::new("unsupportedStack", "Selecciona una pila instalada por Nexum para añadir Perl."))?;
                    if let Some(running) = runtime.processes.get_mut("apache") {
                        if running.stack.id == stack.id && running.child.try_wait()?.is_none() {
                            return Err(EngineError::new("serviceRunning", "Para Apache de esta pila antes de instalar Perl."));
                        }
                    }
                    let installed = provision::install_perl(&self.stack_root(&stack)).await?;
                    return Ok(format!("Strawberry Perl {installed} instalado en la carpeta privada de esta pila."));
                }
                Operation::InstallPhpMyAdmin { version } => {
                    identifier(&version)?;
                    let stack = self.stacks()?.into_iter().find(|stack| stack.id == version && stack.managed)
                        .ok_or_else(|| EngineError::new("unsupportedStack", "Selecciona una pila instalada por Nexum para añadir phpMyAdmin."))?;
                    if let Some(running) = runtime.processes.get_mut("apache") {
                        if running.stack.id == stack.id && running.child.try_wait()?.is_none() {
                            return Err(EngineError::new("serviceRunning", "Para Apache de esta pila antes de instalar phpMyAdmin."));
                        }
                    }
                    let installed = provision::install_phpmyadmin(&self.stack_root(&stack), &stack.php).await?;
                    return Ok(format!("phpMyAdmin {installed} instalado. Inicia Apache para abrirlo desde Bases de datos."));
                }
                Operation::Activate { version } => {
                    identifier(&version)?;
                    if !self.stacks()?.iter().any(|stack| stack.id == version) {
                        return Err(EngineError::new("stackMissing", "La versión no está instalada."));
                    }
                    if let Some(stack) = self.active()? {
                        for service in ["ftp", "apache", "mariadb"] { self.stop(&mut runtime, service, &stack).await?; }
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
                        for service in ["ftp", "apache", "mariadb"] { self.stop(&mut runtime, service, &stack).await?; }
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
