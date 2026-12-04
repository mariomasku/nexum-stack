use std::{fs, io::{Read, Write}, path::{Path, PathBuf}, time::{Duration, Instant}};
use crate::model::{EngineError, Result};
use super::provision;

const MAX_SQL_BYTES: u64 = 32 * 1024 * 1024 * 1024;
const MAX_ZIP_ENTRIES: usize = 10_000;

struct Workspace(PathBuf);

impl Drop for Workspace {
    fn drop(&mut self) { let _ = fs::remove_dir_all(&self.0); }
}

pub(super) struct PreparedDump {
    pub file: fs::File,
    // Drop the input handle before attempting to remove its private workspace.
    _workspace: Option<Workspace>,
}

pub(super) fn prepare(stack: &Path, source: &Path, control: Option<&crate::native_task::Control>) -> Result<PreparedDump> {
    if let Some(control) = control { control.check()?; }
    let invalid = || EngineError::new("invalidDump", "Selecciona un volcado .sql, .sql.gz o .zip con un único SQL.");
    if !source.is_absolute() { return Err(invalid()); }
    let metadata = fs::symlink_metadata(source)?;
    if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() == 0 { return Err(invalid()); }
    let name = source.file_name().and_then(|name| name.to_str()).ok_or_else(invalid)?.to_ascii_lowercase();
    let file = fs::File::open(source)?;
    if name.ends_with(".sql") {
        return Ok(PreparedDump { file, _workspace: None });
    }
    if !name.ends_with(".sql.gz") && !name.ends_with(".zip") { return Err(invalid()); }
    provision::require_acl_support(stack)?;
    let directory = stack.join(format!(".import-sql-{}", uuid::Uuid::new_v4().simple()));
    provision::private_directory(&directory)?;
    let workspace = Workspace(directory);
    let path = workspace.0.join("input.sql");
    let mut output = fs::File::create_new(&path)?;
    if name.ends_with(".sql.gz") {
        copy_sql(flate2::read::MultiGzDecoder::new(file), &mut output, control)?;
    } else {
        let mut archive = zip::ZipArchive::new(file)
            .map_err(|_| EngineError::new("invalidDump", "El ZIP no es válido."))?;
        if archive.len() > MAX_ZIP_ENTRIES { return Err(invalid()); }
        let mut selected = None;
        for index in 0..archive.len() {
            if let Some(control) = control { control.check()?; }
            let entry = archive.by_index(index)
                .map_err(|_| EngineError::new("invalidDump", "No se pudo leer el ZIP. Comprueba si está cifrado o dañado."))?;
            if entry.is_dir() || !entry.name().to_ascii_lowercase().ends_with(".sql") { continue; }
            if selected.is_some() {
                return Err(EngineError::new("ambiguousDump", "El ZIP contiene varios SQL. Selecciona un volcado con un único SQL."));
            }
            let kind = entry.unix_mode().unwrap_or(0) & 0o170000;
            if !matches!(kind, 0 | 0o100000) || entry.size() > MAX_SQL_BYTES { return Err(invalid()); }
            selected = Some(index);
        }
        let index = selected.ok_or_else(invalid)?;
        let entry = archive.by_index(index).map_err(|_| invalid())?;
        // The archive's entry name never becomes a filesystem path.
        copy_sql(entry, &mut output, control)?;
    }
    output.sync_all()?;
    drop(output);
    let file = fs::File::open(path)?;
    Ok(PreparedDump { file, _workspace: Some(workspace) })
}

fn copy_sql(mut input: impl Read, output: &mut fs::File, control: Option<&crate::native_task::Control>) -> Result<()> {
    let deadline = Instant::now() + Duration::from_secs(1800);
    let mut size = 0u64;
    let mut reported = 0u64;
    let mut buffer = [0u8; 64 * 1024];
    loop {
        if let Some(control) = control { control.check()?; }
        if Instant::now() >= deadline {
            return Err(EngineError::new("dumpTimeout", "La preparación del volcado agotó treinta minutos."));
        }
        let count = input.read(&mut buffer)
            .map_err(|_| EngineError::new("invalidDump", "El volcado comprimido está incompleto o dañado."))?;
        if count == 0 { break; }
        size += count as u64;
        if size > MAX_SQL_BYTES {
            return Err(EngineError::new("dumpSize", "El SQL descomprimido supera el límite de 32 GiB."));
        }
        output.write_all(&buffer[..count])?;
        if size / (16 * 1024 * 1024) != reported {
            reported = size / (16 * 1024 * 1024);
            if let Some(control) = control {
                control.progress(&format!("Descomprimiendo SQL · {} MiB", size / (1024 * 1024)), None);
            }
        }
    }
    if size == 0 { return Err(EngineError::new("invalidDump", "El SQL descomprimido está vacío.")); }
    Ok(())
}
