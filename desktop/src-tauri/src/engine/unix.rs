use std::{os::unix::fs::MetadataExt, path::{Path, PathBuf}};
use tokio::process::Command;
use super::{Engine, EngineFuture, capabilities, identifier, database_name, project_name, php_release};
use crate::{model::*, process, protocol};

pub struct UnixEngine;

fn engine_path() -> PathBuf {
    if cfg!(target_os = "macos") {
        PathBuf::from("/Library/Nexum/gestor/lvm-instalador.sh")
    } else {
        PathBuf::from("/opt/nexum/nexum.sh")
    }
}

// Mutating commands can request sudo: do not hand a password to a script
// replaceable by an unprivileged user, including through a parent directory.
fn trusted_engine() -> Result<PathBuf> {
    let path = engine_path();
    let resolved = path.canonicalize().map_err(|_| EngineError::new(
        "engineMissing", format!("Motor no instalado: {}", path.display())))?;
    for parent in resolved.ancestors() {
        let metadata = std::fs::symlink_metadata(parent)?;
        if metadata.uid() != 0 || metadata.mode() & 0o022 != 0 {
            return Err(EngineError::new("untrustedEngine", "Motor o directorio modificable sin permisos de administrador."));
        }
    }
    if !resolved.is_file() {
        return Err(EngineError::new("engineMissing", "El motor no es un archivo normal."));
    }
    Ok(resolved)
}

pub fn clean_environment(command: &mut Command) {
    let values: Vec<_> = std::env::vars_os().filter(|(key, _)| {
        let key = key.to_string_lossy();
        matches!(key.as_ref(), "HOME" | "USER" | "LOGNAME" | "LANG" | "LANGUAGE"
            | "DISPLAY" | "WAYLAND_DISPLAY" | "XAUTHORITY" | "SSH_AUTH_SOCK"
            | "DBUS_SESSION_BUS_ADDRESS" | "TMPDIR" | "http_proxy" | "https_proxy"
            | "no_proxy" | "HTTP_PROXY" | "HTTPS_PROXY" | "NO_PROXY")
            || key.starts_with("LC_") || key.starts_with("XDG_")
    }).collect();
    command.env_clear().envs(values)
        .env("PATH", "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin")
        .env("LVM_UI", "text").env("TERM", "dumb");
}

fn bash_command(path: &Path) -> Command {
    // macOS engine bootstrap installs/checks its own Bash 5 when needed.
    let mut command = Command::new("/bin/bash");
    command.arg(path);
    clean_environment(&mut command);
    command
}

fn query_args(query: Query) -> Result<&'static [&'static str]> {
    Ok(match query {
        Query::Overview => &["gui-vuelta"],
        Query::Projects => &["gui-proyectos"],
        Query::Versions | Query::Databases | Query::Mail => &["gui-datos"],
        Query::Services => &["gui-servicios"],
        Query::Hosts => &["gui-hosts"],
        Query::Docker => &["gui-docker"],
        Query::DockerConnection => &["gui-docker-conexion"],
        Query::Node => &["gui-node"],
        Query::Nginx => &["gui-nginx"],
        Query::Github => &["github", "estado"],
        Query::Tunnel => &["tunel"],
        Query::Cleanup => &["gui-limpieza"],
        Query::Components => &["componentes"],
        Query::VersionCatalog => &["gui-ramas"],
        Query::VersionDates => &["gui-fechas"],
        Query::NativeStackCatalog => return Err(EngineError::new("unsupportedPlatform", "Este catálogo requiere Windows x64.")),
    })
}

fn operation_args(operation: Operation) -> Result<Vec<String>> {
    let args: Vec<String> = match operation {
        Operation::Stack { action } => vec![match action {
            StackAction::Start => "arrancar", StackAction::Stop => "parar", StackAction::Restart => "reiniciar",
        }.into()],
        Operation::Activate { version } => vec!["use".into(), identifier(&version)?.into()],
        Operation::InstallVersions { php, xampp } => {
            if php.len() + xampp.len() == 0 || php.len() + xampp.len() > 32 {
                return Err(EngineError::new("invalidParameter", "Selecciona entre una y 32 versiones."));
            }
            for version in &php { php_release(version)?; }
            for version in &xampp { identifier(version)?; }
            if cfg!(target_os = "macos") && !xampp.is_empty() {
                return Err(EngineError::new("unsupportedPlatform", "El catálogo XAMPP oficial de Linux no se instala en macOS."));
            }
            let php: std::collections::BTreeSet<_> = php.into_iter().collect();
            let xampp: std::collections::BTreeSet<_> = xampp.into_iter().collect();
            let mut args = vec!["instalar".into()];
            if !php.is_empty() {
                args.extend(["--php".into(), php.into_iter().collect::<Vec<_>>().join(",")]);
            }
            if !xampp.is_empty() {
                args.extend(["--xampp".into(), xampp.into_iter().collect::<Vec<_>>().join(",")]);
            }
            args.push("--si".into());
            args
        }
        Operation::UpdateVersion { version } => vec!["actualizar".into(), identifier(&version)?.into(), "--copia".into()],
        Operation::InstallNativeStack { .. } => return Err(EngineError::new("unsupportedPlatform", "Esta pila requiere Windows x64.")),
        Operation::InstallPhpMyAdmin { .. } => return Err(EngineError::new("unsupportedPlatform", "Este instalador de phpMyAdmin requiere Windows x64.")),
        Operation::InstallPerl { .. } => return Err(EngineError::new("unsupportedPlatform", "Este instalador de Perl requiere Windows x64.")),
        Operation::InstallFtp { .. } => return Err(EngineError::new("unsupportedPlatform", "Este servidor FTP requiere Windows x64.")),
        Operation::Service { service, action } => vec!["servicio".into(), service.key().into(), match action {
            ServiceAction::Start => "start", ServiceAction::Stop => "stop", ServiceAction::Restart => "restart",
        }.into()],
        Operation::LoadProject { folder, database, version } => {
            project_name(&folder)?;
            if !database.is_empty() { database_name(&database)?; }
            identifier(&version)?;
            vec!["cargar-proyecto".into(), folder, version, database]
        }
        Operation::UnloadProject => vec!["desmontar-proyecto".into()],
        Operation::ClearCache { folder } => vec!["vaciar-cache".into(), project_name(&folder)?.into()],
        Operation::CreateDatabase { name } => vec!["crear-bd".into(), database_name(&name)?.into()],
        Operation::BackupDatabase { .. } => return Err(EngineError::new("unsupportedPlatform", "Esta copia privada requiere Windows x64.")),
        Operation::ExportDatabase { .. } | Operation::CopyDatabase { .. }
        | Operation::MarkDatabase { .. } | Operation::DeleteDatabase { .. } =>
            return Err(EngineError::new("unsupportedPlatform", "Esta operación SQL requiere Windows x64.")),
        Operation::ImportDatabase { .. } => return Err(EngineError::new("unsupportedPlatform", "Esta importación requiere Windows x64.")),
        Operation::RecoverDatabase { .. } => return Err(EngineError::new("unsupportedPlatform", "Esta recuperación requiere Windows x64.")),
        Operation::Mail { enabled } => vec!["correo".into(), if enabled { "si" } else { "no" }.into()],
        Operation::CloseTunnel => vec!["tunel-cerrar".into()],
    };
    Ok(args)
}

impl Engine for UnixEngine {
    fn diagnose(&self) -> EngineFuture<'_, Diagnostic> {
        Box::pin(async {
            let mut notices = Vec::new();
            let mut engine_version = None;
            let ready = match trusted_engine() {
                Ok(path) => {
                    // Version is metadata read from disk, never execute a service on diagnosis.
                    if let Ok(text) = std::fs::read_to_string(path) {
                        engine_version = text.lines().find_map(|line| {
                            line.strip_prefix("APP_VERSION=").map(|v| v.trim_matches('"').to_owned())
                        });
                    }
                    if engine_version.is_none() {
                        notices.push("No se reconoce APP_VERSION del motor instalado.".into());
                    }
                    engine_version.is_some()
                }
                Err(error) => { notices.push(error.message); false }
            };
            Ok(Diagnostic {
                platform: std::env::consts::OS.into(), architecture: std::env::consts::ARCH.into(),
                engine_path: Some(engine_path().display().to_string()), engine_version,
                app_version: env!("CARGO_PKG_VERSION").into(), ready,
                capabilities: capabilities(ready, false), notices,
            })
        })
    }

    fn query(&self, query: Query) -> EngineFuture<'_, QueryResult> {
        Box::pin(async move {
            let path = trusted_engine()?;
            let args = query_args(query)?;
            let mut command = bash_command(&path);
            command.args(args).env("SUDO_ASKPASS", "/usr/bin/false");
            let output = process::capture(command, 45).await?;
            if output.code != 0 {
                return Err(EngineError::new("engineQuery", output.text));
            }
            Ok(protocol::parse(args[0], &output.text, output.code))
        })
    }

    fn task_command(&self, operation: Operation, bridge: PathBuf) -> Result<Command> {
        let path = trusted_engine()?;
        let args = operation_args(operation)?;
        if !bridge.is_file() {
            return Err(EngineError::new("bridgeMissing", "No se encuentra el puente de tareas incluido en la aplicación."));
        }
        let mut command = Command::new("/usr/bin/python3");
        command.arg("-I").arg(bridge).arg(path).args(args);
        clean_environment(&mut command);
        Ok(command)
    }
}
