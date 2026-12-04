use std::{fs, path::{Path, PathBuf}};
use crate::{model::{EngineError, Record, Result}, process};
use super::{provision, WindowsEngine};

async fn sql(stack: &Path, statement: &str) -> Result<String> {
    let configuration = stack.join("conf/client.ini");
    let metadata = fs::symlink_metadata(&configuration)?;
    if !metadata.is_file() || provision::is_reparse(&metadata) {
        return Err(EngineError::new("invalidConfiguration", "El fichero privado de MariaDB no es válido."));
    }
    let mut command = WindowsEngine::command(&stack.join("mariadb/bin/mariadb.exe"));
    command.current_dir(stack)
        .arg(format!("--defaults-file={}", configuration.display()))
        .args(["--protocol=tcp", "--host=127.0.0.1", "--user=root", "--connect-timeout=5",
            "--default-character-set=utf8mb4", "--batch", "--skip-column-names", "--raw"])
        .arg(format!("--port={}", provision::DB_PORT));
    let output = process::capture_with_input(command, 15, statement.as_bytes()).await?;
    if output.code != 0 {
        return Err(EngineError::new("databaseOperation",
            "MariaDB rechazó la operación. Comprueba las credenciales privadas y que el nombre de la base esté disponible."));
    }
    Ok(output.text)
}

pub(super) async fn list(stack: &Path, id: &str) -> Result<Vec<Record>> {
    let output = sql(stack, "SELECT HEX(SCHEMA_NAME) FROM information_schema.SCHEMATA
        WHERE SCHEMA_NAME NOT IN ('mysql','information_schema','performance_schema','sys') ORDER BY SCHEMA_NAME").await?;
    let mut records = Vec::new();
    for line in output.lines().filter(|line| !line.is_empty()) {
        if line.len() % 2 != 0 || !line.bytes().all(|byte| byte.is_ascii_hexdigit()) {
            return Err(EngineError::new("databaseResponse", "La respuesta de MariaDB no tiene el formato esperado."));
        }
        let bytes = (0..line.len()).step_by(2)
            .map(|index| u8::from_str_radix(&line[index..index + 2], 16))
            .collect::<std::result::Result<Vec<_>, _>>()
            .map_err(|_| EngineError::new("databaseResponse", "Nombre de base no válido."))?;
        let name = String::from_utf8(bytes)
            .map_err(|_| EngineError::new("databaseResponse", "Nombre de base no válido en UTF-8."))?;
        records.push(Record { kind: "D".into(), fields: vec![id.into(), name, "0".into(), "".into()] });
    }
    Ok(records)
}

pub(super) fn recovery_records(stack: &Path, id: &str) -> Result<(Vec<Record>, Vec<String>)> {
    let root = stack.join("backups");
    let metadata = match fs::symlink_metadata(&root) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok((Vec::new(), Vec::new())),
        Err(error) => return Err(error.into()),
    };
    if !metadata.is_dir() || provision::is_reparse(&metadata) {
        return Err(EngineError::new("invalidBackupPath", "La carpeta de copias no es válida."));
    }
    let mut notices = Vec::new();
    let mut records = Vec::new();
    for entry in fs::read_dir(root)? {
        let entry = entry?;
        let folder = fs::symlink_metadata(entry.path())?;
        if !folder.is_dir() || provision::is_reparse(&folder) { continue; }
        let path = entry.path().join("import.json");
        let metadata = match fs::symlink_metadata(&path) {
            Ok(metadata) => metadata,
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => continue,
            Err(error) => return Err(error.into()),
        };
        if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() > 16384 {
            notices.push(format!("Registro de importación no válido en {}.", path.display()));
            continue;
        }
        let record: serde_json::Value = match serde_json::from_slice(&fs::read(&path)?) {
            Ok(record) => record,
            Err(_) => {
                notices.push(format!("Registro de importación ilegible en {}.", path.display()));
                continue;
            }
        };
        if !matches!(record["state"].as_str(), Some("completed" | "restored" | "notStarted" | "resolved")) {
            let backup = entry.file_name().to_string_lossy().into_owned();
            if validate_record(&record, id, &backup).is_ok() {
                    records.push(Record { kind: if record["state"] == "deleted" { "E" } else { "R" }.into(), fields: vec![
                    backup, record["database"].as_str().unwrap_or_default().into(),
                    record["state"].as_str().unwrap_or_default().into(), id.into(),
                ] });
            } else {
                notices.push(format!("Registro de recuperación no válido en {}.", path.display()));
            }
        }
    }
    records.sort_by(|left, right| left.fields[0].cmp(&right.fields[0]));
    Ok((records, notices))
}

fn editable_name(name: &str) -> Result<()> {
    crate::engine::database_name(name)?;
    if ["mysql", "information_schema", "performance_schema", "sys"].iter().any(|system| name.eq_ignore_ascii_case(system)) {
        return Err(EngineError::new("protectedDatabase", "Este nombre está reservado para bases del sistema."));
    }
    Ok(())
}

pub(super) async fn create(stack: &Path, name: &str) -> Result<()> {
    editable_name(name)?;
    // Validation restricts names to ASCII identifiers. Keep the SQL identifier quoted.
    sql(stack, &format!("CREATE DATABASE `{name}` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci")).await?;
    Ok(())
}

pub(super) async fn backup(stack: &Path, id: &str, name: &str) -> Result<PathBuf> {
    // Validate against the server's inventory, including names with Unicode.
    if !list(stack, id).await?.iter().any(|record| record.fields[1] == name) {
        return Err(EngineError::new("databaseMissing", "La base seleccionada ya no está disponible en esta pila."));
    }
    let root = stack.join("backups");
    match fs::symlink_metadata(&root) {
        Ok(metadata) if metadata.is_dir() && !provision::is_reparse(&metadata) => {}
        Ok(_) => return Err(EngineError::new("invalidBackupPath", "La carpeta de copias no es válida.")),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => provision::private_directory(&root)?,
        Err(error) => return Err(error.into()),
    }
    provision::require_acl_support(&root)?;
    let destination = root.join(format!("database-{}", uuid::Uuid::new_v4().simple()));
    provision::private_directory(&destination)?;
    let partial = destination.join("database.sql.partial");
    let configuration = stack.join("conf/client.ini");
    let result = async {
        let metadata = fs::symlink_metadata(&configuration)?;
        if !metadata.is_file() || provision::is_reparse(&metadata) {
            return Err(EngineError::new("invalidConfiguration", "El fichero privado de MariaDB no es válido."));
        }
        let mut command = WindowsEngine::command(&stack.join("mariadb/bin/mariadb-dump.exe"));
        command.current_dir(stack)
            .arg(format!("--defaults-file={}", configuration.display()))
            .args(["--protocol=tcp", "--host=127.0.0.1", "--user=root", "--connect-timeout=5",
                "--default-character-set=utf8mb4", "--lock-all-tables", "--routines", "--events",
                "--triggers", "--hex-blob"])
            .arg(format!("--port={}", provision::DB_PORT))
            .arg(format!("--result-file={}", partial.display()))
            .arg("--").arg(name);
        if process::capture(command, 1800).await?.code != 0 {
            return Err(EngineError::new("databaseBackup", "MariaDB no pudo completar la copia SQL."));
        }
        let file = fs::OpenOptions::new().read(true).write(true).open(&partial)?;
        if file.metadata()?.len() == 0 {
            return Err(EngineError::new("databaseBackup", "La copia SQL está vacía."));
        }
        file.sync_all()?;
        drop(file);
        fs::write(destination.join("metadata.json"), serde_json::to_vec_pretty(&serde_json::json!({
            "schemaVersion": 1, "stack": id, "database": name, "format": "mariadb-sql",
            "createdUnixSeconds": std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH)
                .map_err(|_| EngineError::new("clock", "La fecha del sistema no es válida."))?.as_secs(),
        })).map_err(|_| EngineError::new("databaseBackup", "No se pudo registrar la copia SQL."))?)?;
        let output = destination.join("database.sql");
        fs::rename(&partial, &output)?;
        Ok(output)
    }.await;
    if result.is_err() && fs::remove_dir_all(&destination).is_err() {
        return Err(EngineError::new("databaseBackup",
            format!("La copia falló y dejó archivos incompletos en {}.", destination.display())));
    }
    result
}

fn journal(directory: &Path, id: &str, name: &str, state: &str) -> Result<()> {
    let temporary = directory.join(format!(".state-{}", uuid::Uuid::new_v4().simple()));
    let bytes = serde_json::to_vec_pretty(&serde_json::json!({
        "schemaVersion": 1, "stack": id, "database": name, "state": state,
        "backup": "database.sql",
        "temporaryUser": format!("nexum_import_{}", directory.file_name().unwrap_or_default().to_string_lossy().trim_start_matches("database-")),
        "temporaryUserHost": "127.0.0.1"
    })).map_err(|_| EngineError::new("importJournal", "No se pudo registrar la importación."))?;
    let mut file = fs::File::create_new(&temporary)?;
    use std::io::Write;
    file.write_all(&bytes)?;
    file.sync_all()?;
    drop(file);
    fs::rename(temporary, directory.join("import.json"))?;
    Ok(())
}

async fn stream_dump(stack: &Path, configuration: &Path, user: &str, name: &str, file: fs::File) -> Result<()> {
    use std::process::Stdio;
    use tokio::time::{timeout, Duration};
    let metadata = fs::symlink_metadata(configuration)?;
    if !metadata.is_file() || provision::is_reparse(&metadata) {
        return Err(EngineError::new("invalidConfiguration", "El fichero privado del cliente no es válido."));
    }
    let mut command = WindowsEngine::command(&stack.join("mariadb/bin/mariadb.exe"));
    command.current_dir(stack).arg(format!("--defaults-file={}", configuration.display()))
        .args(["--protocol=tcp", "--host=127.0.0.1", "--connect-timeout=5", "--skip-reconnect",
            "--default-character-set=utf8mb4", "--batch", "--binary-mode", "--sandbox", "--local-infile=0"])
        .arg(format!("--port={}", provision::DB_PORT)).arg(format!("--user={user}"))
        .arg(format!("--database={name}"));
    process::configure(&mut command);
    // The dump may contain credentials or data. Keep client output out of task logs.
    command.stdin(Stdio::from(file)).stdout(Stdio::null()).stderr(Stdio::null());
    let mut child = command.spawn()?;
    let tree = process::TreeGuard::new(&child)?;
    let result = timeout(Duration::from_secs(1800), child.wait()).await;
    match result {
        Ok(Ok(status)) if status.success() => Ok(()),
        Ok(Ok(_)) => Err(EngineError::new("databaseImport", "MariaDB rechazó el volcado SQL.")),
        Ok(Err(error)) => {
            drop(tree);
            let _ = child.kill().await;
            Err(error.into())
        }
        Err(_) => {
            drop(tree);
            let _ = child.kill().await;
            Err(EngineError::new("databaseImport", "La importación agotó el tiempo disponible."))
        }
    }
}

async fn reset(stack: &Path, name: &str, definition: &str) -> Result<()> {
    sql(stack, &format!("DROP DATABASE IF EXISTS `{name}`; CREATE DATABASE `{name}` {definition};")).await?;
    Ok(())
}

async fn schema_definition(stack: &Path, name: &str) -> Result<String> {
    let encoded_name: String = name.bytes().map(|byte| format!("{byte:02x}")).collect();
    let options = sql(stack, &format!(
        "SELECT DEFAULT_CHARACTER_SET_NAME, DEFAULT_COLLATION_NAME FROM information_schema.SCHEMATA WHERE HEX(SCHEMA_NAME) = UPPER('{encoded_name}')"
    )).await?;
    let options: Vec<_> = options.trim().split('\t').collect();
    if options.len() != 2 || options.iter().any(|value| value.is_empty()
        || !value.bytes().all(|byte| byte.is_ascii_alphanumeric() || byte == b'_')) {
        return Err(EngineError::new("databaseResponse", "No se pudieron leer las opciones del esquema."));
    }
    Ok(format!("CHARACTER SET {} COLLATE {}", options[0], options[1]))
}

pub(super) async fn import(stack: &Path, id: &str, name: &str, source: &Path) -> Result<String> {
    crate::engine::database_name(name)?;
    crate::native_task::progress("Preparando volcado SQL", None);
    let (stack_path, source_path, control) = (stack.to_path_buf(), source.to_path_buf(), crate::native_task::current());
    let input = tokio::task::spawn_blocking(move || super::dump::prepare(&stack_path, &source_path, control.as_ref())).await
        .map_err(|_| EngineError::new("dumpPreparation", "No se pudo preparar el volcado."))??;
    crate::native_task::critical("Creando copia previa y aplicando importación. La restauración debe poder terminar.")?;
    let definition = schema_definition(stack, name).await?;
    // backup() also checks existence and excludes system databases.
    let backup = backup(stack, id, name).await?;
    let directory = backup.parent().ok_or_else(|| EngineError::new("importJournal", "Falta la carpeta de copia."))?;
    fs::write(directory.join("schema.sql"), format!("CREATE DATABASE `{name}` {definition};\n"))?;
    journal(directory, id, name, "prepared")?;
    let user = format!("nexum_import_{}", directory.file_name().unwrap_or_default().to_string_lossy().trim_start_matches("database-"));
    let password = format!("{}{}", uuid::Uuid::new_v4().simple(), uuid::Uuid::new_v4().simple());
    let configuration = directory.join("import-client.ini");
    let grants = name.replace('_', "\\_");
    let preparation = async {
        fs::write(&configuration, format!("[client]\npassword={password}\n"))?;
        // Names and account credentials are generated or restricted to ASCII identifiers.
        // Escape '_' because GRANT treats database names as patterns.
        sql(stack, &format!("CREATE USER '{user}'@'127.0.0.1' IDENTIFIED BY '{password}'; GRANT ALL PRIVILEGES ON `{grants}`.* TO '{user}'@'127.0.0.1';")).await?;
        Ok::<(), EngineError>(())
    }.await;
    if let Err(error) = preparation {
        let cleanup = sql(stack, &format!("DROP USER IF EXISTS '{user}'@'127.0.0.1';")).await;
        if configuration.exists() { let _ = fs::remove_file(&configuration); }
        if cleanup.is_err() {
            return Err(EngineError::new("importCleanup", format!("No se preparó la importación. Revisa la cuenta temporal registrada en {}.", directory.display())));
        }
        let _ = journal(directory, id, name, "notStarted");
        return Err(error);
    }
    let mut modified = false;
    let result = async {
        journal(directory, id, name, "importing")?;
        modified = true;
        crate::native_task::progress("Importando SQL en la base seleccionada", None);
        reset(stack, name, &definition).await?;
        stream_dump(stack, &configuration, &user, name, input.file).await?;
        let dependent_objects = sql(stack, &format!(
            "SELECT (SELECT COUNT(*) FROM information_schema.VIEWS WHERE DEFINER = '{user}@127.0.0.1')
             + (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE DEFINER = '{user}@127.0.0.1')
             + (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE DEFINER = '{user}@127.0.0.1')
             + (SELECT COUNT(*) FROM information_schema.EVENTS WHERE DEFINER = '{user}@127.0.0.1');"
        )).await?;
        if dependent_objects.trim() != "0" {
            return Err(EngineError::new("unsupportedDefiner", "El volcado creó objetos dependientes de la cuenta temporal."));
        }
        Ok::<(), EngineError>(())
    }.await;
    let outcome = match result {
        Ok(()) => {
            journal(directory, id, name, "completed")
                .map(|()| format!("Importación completada. Copia previa en {}.", backup.display()))
        }
        Err(error) if !modified => Err(error),
        Err(_) => {
            crate::native_task::progress("Restaurando copia previa tras el fallo", None);
            let restore = async {
                let _ = journal(directory, id, name, "restoring");
                let file = fs::File::open(&backup)?;
                reset(stack, name, &definition).await?;
                stream_dump(stack, &stack.join("conf/client.ini"), "root", name, file).await
            }.await;
            let state = if restore.is_ok() { "restored" } else { "needsRecovery" };
            let _ = journal(directory, id, name, state);
            let message = if restore.is_ok() { "La importación falló. Se restauró la copia previa." }
                else { "La importación y la restauración fallaron. La base requiere recuperación desde la copia previa." };
            Err(EngineError::new("databaseImport", format!("{message} Copia en {}.", backup.display())))
        }
    };
    let cleanup = sql(stack, &format!("DROP USER IF EXISTS '{user}'@'127.0.0.1';")).await;
    let remove = fs::remove_file(configuration);
    if cleanup.is_err() || remove.is_err() {
        let _ = journal(directory, id, name, if outcome.is_ok() { "cleanupPending" } else { "needsRecovery" });
        return Err(EngineError::new("importCleanup", format!(
            "La operación SQL terminó, pero quedaron credenciales de importación por retirar. Consulta import.json en {}.", directory.display())));
    }
    outcome
}

fn validate_record(record: &serde_json::Value, id: &str, backup: &str) -> Result<()> {
    let invalid = || EngineError::new("invalidRecovery", "El registro de recuperación no es válido.");
    let suffix = backup.strip_prefix("database-").ok_or_else(invalid)?;
    if suffix.len() != 32 || !suffix.bytes().all(|byte| byte.is_ascii_hexdigit()) {
        return Err(invalid());
    }
    let name = record["database"].as_str().ok_or_else(invalid)?;
    crate::engine::database_name(name)?;
    if ["mysql", "information_schema", "performance_schema", "sys"].iter().any(|system| name.eq_ignore_ascii_case(system))
        || record["schemaVersion"] != 1 || record["stack"].as_str() != Some(id)
        || record["backup"].as_str() != Some("database.sql")
        || record["temporaryUser"].as_str() != Some(format!("nexum_import_{suffix}").as_str())
        || record["temporaryUserHost"].as_str() != Some("127.0.0.1")
        || !matches!(record["state"].as_str(), Some("prepared" | "importing" | "restoring" | "needsRecovery" | "cleanupPending" | "deleting" | "deleted")) {
        return Err(invalid());
    }
    Ok(())
}

fn recovery_file(path: &Path, maximum: Option<u64>) -> Result<fs::File> {
    let metadata = fs::symlink_metadata(path)?;
    if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() == 0
        || maximum.is_some_and(|maximum| metadata.len() > maximum) {
        return Err(EngineError::new("invalidRecovery", "Un fichero de recuperación no es válido."));
    }
    Ok(fs::File::open(path)?)
}

pub(super) async fn recover(stack: &Path, id: &str, backup_id: &str, restore: bool) -> Result<String> {
    use std::io::Read;
    let suffix = backup_id.strip_prefix("database-")
        .filter(|suffix| suffix.len() == 32 && suffix.bytes().all(|byte| byte.is_ascii_hexdigit()))
        .ok_or_else(|| EngineError::new("invalidRecovery", "Identificador de copia no válido."))?;
    let directory = stack.join("backups").join(backup_id);
    for path in [stack.join("backups"), directory.clone()] {
        let metadata = fs::symlink_metadata(path)?;
        if !metadata.is_dir() || provision::is_reparse(&metadata) {
            return Err(EngineError::new("invalidRecovery", "La carpeta de recuperación no es válida."));
        }
    }
    let mut bytes = Vec::new();
    recovery_file(&directory.join("import.json"), Some(16384))?.read_to_end(&mut bytes)?;
    let record: serde_json::Value = serde_json::from_slice(&bytes)
        .map_err(|_| EngineError::new("invalidRecovery", "No se pudo leer el registro de recuperación."))?;
    validate_record(&record, id, backup_id)?;
    let name = record["database"].as_str()
        .ok_or_else(|| EngineError::new("invalidRecovery", "Falta la base de recuperación."))?;
    let mut current_backup = None;
    if restore {
        let dump = recovery_file(&directory.join("database.sql"), None)?;
        let mut schema = String::new();
        recovery_file(&directory.join("schema.sql"), Some(16384))?.read_to_string(&mut schema)?;
        let prefix = format!("CREATE DATABASE `{name}` ");
        let definition = schema.trim().strip_prefix(&prefix).and_then(|value| value.strip_suffix(';'))
            .ok_or_else(|| EngineError::new("invalidRecovery", "La definición del esquema no es válida."))?;
        let tokens: Vec<_> = definition.split_whitespace().collect();
        if tokens.len() != 5 || tokens[0..2] != ["CHARACTER", "SET"] || tokens[3] != "COLLATE"
            || [tokens[2], tokens[4]].iter().any(|value| value.is_empty()
                || !value.bytes().all(|byte| byte.is_ascii_alphanumeric() || byte == b'_')) {
            return Err(EngineError::new("invalidRecovery", "Charset o collation del esquema no válidos."));
        }
        if list(stack, id).await?.iter().any(|record| record.fields[1] == name) {
            current_backup = Some(backup(stack, id, name).await?);
        }
        journal(&directory, id, name, "restoring")?;
        let result = async {
            reset(stack, name, definition).await?;
            stream_dump(stack, &stack.join("conf/client.ini"), "root", name, dump).await
        }.await;
        if result.is_err() {
            let _ = journal(&directory, id, name, "needsRecovery");
            let saved = current_backup.as_ref().map(|path| format!(" Copia del estado anterior en {}.", path.display())).unwrap_or_default();
            return Err(EngineError::new("databaseRecovery", format!(
                "La restauración falló. La copia original sigue en {}.{saved}", directory.display())));
        }
    }
    let cleanup = sql(stack, &format!("DROP USER IF EXISTS 'nexum_import_{suffix}'@'127.0.0.1';")).await;
    if let Err(error) = cleanup {
        let _ = journal(&directory, id, name, if restore { "cleanupPending" } else { record["state"].as_str().unwrap_or("needsRecovery") });
        return Err(error);
    }
    match fs::remove_file(directory.join("import-client.ini")) {
        Ok(()) => {}
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
        Err(error) => {
            let _ = journal(&directory, id, name, "cleanupPending");
            return Err(error.into());
        }
    }
    journal(&directory, id, name, if restore { "restored" } else { "resolved" })?;
    let saved = current_backup.map(|path| format!(" Estado anterior guardado en {}.", path.display())).unwrap_or_default();
    Ok(format!("Recuperación resuelta.{} Copia original conservada en {}.", saved, directory.display()))
}

pub(super) async fn export(stack: &Path, id: &str, name: &str, destination: &Path) -> Result<String> {
    if !destination.is_absolute()
        || !destination.extension().and_then(|extension| extension.to_str()).is_some_and(|extension| extension.eq_ignore_ascii_case("sql")) {
        return Err(EngineError::new("invalidExportPath", "Elige un archivo SQL nuevo con ruta absoluta."));
    }
    let parent = destination.parent().ok_or_else(|| EngineError::new("invalidExportPath", "Falta la carpeta de destino."))?;
    for ancestor in parent.ancestors() {
        let metadata = fs::symlink_metadata(ancestor)?;
        if !metadata.is_dir() || provision::is_reparse(&metadata) {
            return Err(EngineError::new("invalidExportPath", "La carpeta de exportación contiene una redirección o un archivo."));
        }
    }
    match fs::symlink_metadata(destination) {
        Ok(_) => return Err(EngineError::new("exportExists", "El destino ya está ocupado. Elige un nombre nuevo.")),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
        Err(error) => return Err(error.into()),
    }
    provision::require_acl_support(parent)?;
    crate::native_task::progress("Generando volcado SQL para exportación", None);
    let source = backup(stack, id, name).await?;
    let directory = parent.join(format!(".nexum-export-{}", uuid::Uuid::new_v4().simple()));
    provision::private_directory(&directory).map_err(|error| EngineError::new("databaseExport", format!(
        "No se pudo preparar el destino. {} Copia privada conservada en {}.", error.message, source.display())))?;
    let temporary = directory.join("database.sql");
    let (input, output) = (source.clone(), temporary.clone());
    crate::native_task::progress("Guardando exportación en el destino elegido", None);
    let result = async {
        tokio::task::spawn_blocking(move || {
            let expected = fs::metadata(&input)?.len();
            if fs::copy(input, &output)? != expected {
                return Err(std::io::Error::other("Copia SQL incompleta."));
            }
            fs::OpenOptions::new().write(true).open(output)?.sync_all()
        }).await.map_err(|_| EngineError::new("databaseExport", "La exportación se interrumpió."))??;
        // MoveFileW fails if the destination appeared while the dump was generated.
        use std::os::windows::ffi::OsStrExt;
        let source_wide: Vec<_> = temporary.as_os_str().encode_wide().chain([0]).collect();
        let destination_wide: Vec<_> = destination.as_os_str().encode_wide().chain([0]).collect();
        if unsafe { windows_sys::Win32::Storage::FileSystem::MoveFileW(source_wide.as_ptr(), destination_wide.as_ptr()) } == 0 {
            return Err(EngineError::new("databaseExport", "No se pudo publicar el SQL. Comprueba permisos y que el destino siga libre."));
        }
        Ok::<(), EngineError>(())
    }.await;
    let cleanup = fs::remove_dir_all(&directory);
    if let Err(error) = result {
        let leftover = if cleanup.is_err() { format!(" Quedaron archivos temporales en {}.", directory.display()) } else { String::new() };
        return Err(EngineError::new("databaseExport", format!("{} Copia privada conservada en {}.{leftover}", error.message, source.display())));
    }
    if cleanup.is_err() {
        return Err(EngineError::new("exportCleanup", format!("SQL exportado en {}, con carpeta temporal pendiente en {}.", destination.display(), directory.display())));
    }
    Ok(format!("SQL exportado en {}. Copia privada conservada en {}.", destination.display(), source.display()))
}

pub(super) fn marks(stack: &Path) -> Result<std::collections::BTreeSet<String>> {
    let configuration = fs::symlink_metadata(stack.join("conf"))?;
    if !configuration.is_dir() || provision::is_reparse(&configuration) {
        return Err(EngineError::new("invalidDatabaseMarks", "La carpeta de configuración no es válida."));
    }
    let path = stack.join("conf/database-marks.json");
    let metadata = match fs::symlink_metadata(&path) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(Default::default()),
        Err(error) => return Err(error.into()),
    };
    if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() > 1024 * 1024 {
        return Err(EngineError::new("invalidDatabaseMarks", "El registro de marcas no es válido."));
    }
    let marks: std::collections::BTreeSet<String> = serde_json::from_slice(&fs::read(path)?)
        .map_err(|_| EngineError::new("invalidDatabaseMarks", "No se pudo leer el registro de marcas."))?;
    for name in &marks { editable_name(name)?; }
    Ok(marks)
}

fn save_mark(stack: &Path, name: &str, marked: bool) -> Result<()> {
    let mut values = marks(stack)?;
    if marked { values.insert(name.into()); } else { values.remove(name); }
    let bytes = serde_json::to_vec_pretty(&values)
        .map_err(|_| EngineError::new("invalidDatabaseMarks", "No se pudieron guardar las marcas."))?;
    if bytes.len() > 1024 * 1024 {
        return Err(EngineError::new("invalidDatabaseMarks", "El registro de marcas supera su límite."));
    }
    let temporary = stack.join("conf").join(format!(".database-marks-{}", uuid::Uuid::new_v4().simple()));
    let result = (|| {
        use std::io::Write;
        let mut file = fs::File::create_new(&temporary)?;
        file.write_all(&bytes)?;
        file.sync_all()?;
        drop(file);
        fs::rename(&temporary, stack.join("conf/database-marks.json"))?;
        Ok::<(), EngineError>(())
    })();
    if result.is_err() { let _ = fs::remove_file(temporary); }
    result
}

pub(super) async fn mark(stack: &Path, id: &str, name: &str, marked: bool) -> Result<String> {
    editable_name(name)?;
    if !list(stack, id).await?.iter().any(|record| record.fields[1] == name) {
        return Err(EngineError::new("databaseMissing", "La base seleccionada ya no está disponible."));
    }
    save_mark(stack, name, marked)?;
    let message = if marked { "Base marcada para borrar. No se han modificado sus datos." }
        else { "Marca retirada. No se han modificado los datos." };
    Ok(message.into())
}

pub(super) async fn delete(stack: &Path, id: &str, name: &str, confirmation: &str) -> Result<String> {
    editable_name(name)?;
    if confirmation != name {
        return Err(EngineError::new("databaseConfirmation", "Escribe el nombre exacto de la base para confirmar el borrado."));
    }
    // Read metadata before touching SQL so a damaged registry cannot cause a partial deletion.
    marks(stack)?;
    let definition = schema_definition(stack, name).await?;
    crate::native_task::progress("Creando copia previa al borrado", None);
    let backup = backup(stack, id, name).await?;
    let directory = backup.parent().ok_or_else(|| EngineError::new("deleteJournal", "Falta la carpeta de copia."))?;
    let result = async {
        use std::io::Write;
        let mut schema = fs::File::create_new(directory.join("schema.sql"))?;
        schema.write_all(format!("CREATE DATABASE `{name}` {definition};\n").as_bytes())?;
        schema.sync_all()?;
        drop(schema);
        journal(directory, id, name, "deleting")?;
        crate::native_task::progress("Borrando la base con copia previa conservada", None);
        sql(stack, &format!("DROP DATABASE `{name}`;")).await?;
        journal(directory, id, name, "deleted")?;
        save_mark(stack, name, false)?;
        Ok::<(), EngineError>(())
    }.await;
    if let Err(error) = result {
        return Err(EngineError::new("databaseDelete", format!(
            "El borrado o su registro no se completó. Comprueba el estado de la base. {} Copia conservada en {}.",
            error.message, backup.display())));
    }
    Ok(format!("Base {name} borrada. Copia recuperable conservada en {}. Los archivos y ajustes del proyecto se conservan.", backup.display()))
}

pub(super) async fn copy(stack: &Path, id: &str, name: &str, target: &str) -> Result<String> {
    crate::engine::database_name(target)?;
    if name.eq_ignore_ascii_case(target) {
        return Err(EngineError::new("sameDatabase", "Origen y destino deben ser bases diferentes."));
    }
    let databases = list(stack, id).await?;
    if databases.iter().any(|record| record.fields[1].eq_ignore_ascii_case(target)) {
        return Err(EngineError::new("databaseExists", "La base de destino ya existe. Elige un nombre nuevo."));
    }
    crate::native_task::progress("Creando copia SQL de la base de origen", None);
    let source = backup(stack, id, name).await?;
    let definition = schema_definition(stack, name).await?;
    create(stack, target).await?;
    let result = async {
        sql(stack, &format!("ALTER DATABASE `{target}` {definition};")).await?;
        import(stack, id, target, &source).await
    }.await;
    match result {
        Ok(message) => Ok(format!("Base copiada a {target} en la pila activa. {message}")),
        Err(error) => Err(EngineError::new("databaseCopy", format!(
            "La copia a {target} no se completó. El destino se conserva para revisión. {} Volcado del origen en {}.",
            error.message, source.display()))),
    }
}
