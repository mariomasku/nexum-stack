use std::{collections::BTreeMap, fs, path::{Path, PathBuf}};
use crate::{engine::{database_name, project_name}, model::{EngineError, Result}};
use super::provision;

pub(super) fn validate_project(root: &Path, folder: &str) -> Result<()> {
    project_name(folder)?;
    for path in [root.join("projects"), root.join("projects").join(folder)] {
        let metadata = fs::symlink_metadata(path)?;
        if !metadata.is_dir() || provision::is_reparse(&metadata) {
            return Err(EngineError::new("invalidProject", "Selecciona un proyecto nativo con carpeta normal."));
        }
    }
    Ok(())
}

fn path(stack: &Path) -> PathBuf { stack.join("conf/project-links.json") }

pub(super) fn read(stack: &Path) -> Result<BTreeMap<String, String>> {
    let configuration = fs::symlink_metadata(stack.join("conf"))?;
    if !configuration.is_dir() || provision::is_reparse(&configuration) {
        return Err(EngineError::new("invalidProjectLinks", "La carpeta de configuración de la pila no es válida."));
    }
    let path = path(stack);
    let metadata = match fs::symlink_metadata(&path) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(BTreeMap::new()),
        Err(error) => return Err(error.into()),
    };
    if !metadata.is_file() || provision::is_reparse(&metadata) || metadata.len() > 1024 * 1024 {
        return Err(EngineError::new("invalidProjectLinks", "El registro de asociaciones no es válido."));
    }
    let links: BTreeMap<String, String> = serde_json::from_slice(&fs::read(path)?)
        .map_err(|_| EngineError::new("invalidProjectLinks", "No se pudo leer el registro de asociaciones."))?;
    for (database, folder) in &links {
        database_name(database)?;
        project_name(folder)?;
    }
    Ok(links)
}

pub(super) fn assign(root: &Path, stack: &Path, database: &str, folder: &str) -> Result<()> {
    validate_project(root, folder)?;
    database_name(database)?;
    let mut links = read(stack)?;
    links.insert(database.into(), folder.into());
    let target = path(stack);
    let temporary = stack.join("conf").join(format!(".project-links-{}", uuid::Uuid::new_v4().simple()));
    let result = (|| {
        use std::io::Write;
        let data = serde_json::to_vec_pretty(&links)
            .map_err(|_| EngineError::new("invalidProjectLinks", "No se pudo guardar la asociación."))?;
        if data.len() > 1024 * 1024 {
            return Err(EngineError::new("invalidProjectLinks", "El registro de asociaciones supera su límite."));
        }
        let mut file = fs::File::create_new(&temporary)?;
        file.write_all(&data)?;
        file.sync_all()?;
        drop(file);
        fs::rename(&temporary, target)?;
        Ok(())
    })();
    if result.is_err() { let _ = fs::remove_file(temporary); }
    result
}
