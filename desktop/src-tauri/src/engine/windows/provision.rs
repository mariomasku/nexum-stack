use std::{
    ffi::OsStr, fs::{self, File}, io::{self, Read, Write},
    os::windows::{ffi::OsStrExt, fs::MetadataExt},
    path::{Path, PathBuf}, time::Duration,
};

use serde::Deserialize;
use sha2::{Digest, Sha256};
use windows_sys::Win32::{
    Foundation::{CloseHandle, LocalFree, ERROR_SUCCESS},
    Security::{
        Authorization::{ConvertSidToStringSidW, ConvertStringSecurityDescriptorToSecurityDescriptorW},
        GetTokenInformation, TokenUser, SECURITY_ATTRIBUTES, TOKEN_QUERY, TOKEN_USER,
    },
    Storage::FileSystem::{CreateDirectoryW, GetVolumeInformationW, GetVolumePathNameW, FILE_ATTRIBUTE_REPARSE_POINT},
    System::{
        Registry::{RegGetValueW, HKEY_LOCAL_MACHINE, RRF_RT_REG_DWORD, RRF_SUBKEY_WOW6432KEY, RRF_SUBKEY_WOW6464KEY},
        SystemServices::FILE_PERSISTENT_ACLS,
        Threading::{GetCurrentProcess, OpenProcessToken},
    },
};

use super::{Stack, WindowsEngine};
use crate::{model::{EngineError, Record, Result}, process};

pub(super) const HTTP_PORT: u16 = 8080;
pub(super) const DB_PORT: u16 = 3307;
const MAX_EXTRACTED: u64 = 1024 * 1024 * 1024;
const MAX_ENTRIES: usize = 20_000;

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Package {
    version: String,
    url: String,
    archive_url: Option<String>,
    sha256: String,
    bytes: u64,
    directory: Option<String>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Catalog {
    id: String,
    architecture: String,
    visual_cpp_minimum: (u32, u32, u32),
    apache: Package,
    php: Package,
    mariadb: Package,
}

fn catalog() -> Result<Catalog> {
    let catalog: Catalog = serde_json::from_str(include_str!(concat!(
        env!("CARGO_MANIFEST_DIR"), "/../migration/windows-x64.json"
    ))).map_err(|_| EngineError::new("invalidCatalog", "El catálogo Windows incluido no es válido."))?;
    super::identifier(&catalog.id)?;
    if std::env::consts::ARCH != catalog.architecture {
        return Err(EngineError::new("unsupportedPlatform", "La pila del catálogo requiere Windows x64."));
    }
    Ok(catalog)
}

pub(super) fn records(stacks: &Path) -> Result<(Record, Option<String>)> {
    let catalog = catalog()?;
    let runtime = require_runtime(&catalog);
    let occupied = exists(&stacks.join(&catalog.id))?;
    let available = if occupied { "ocupada" } else if runtime.is_err() { "runtime" } else { "disponible" };
    Ok((Record { kind: "W".into(), fields: vec![
        catalog.id, catalog.php.version, catalog.apache.version, catalog.mariadb.version, available.into(),
    ] }, runtime.err().map(|error| error.message)))
}

pub(super) async fn install(root: &Path, id: &str) -> Result<()> {
    let catalog = catalog()?;
    if id != catalog.id {
        return Err(EngineError::new("invalidParameter", "La pila solicitada no está en el catálogo Windows."));
    }
    require_runtime(&catalog)?;
    let stacks = stack_directory(root, true)?;
    require_acl_support(&stacks)?;
    let destination = stacks.join(&catalog.id);
    if exists(&destination)? {
        return Err(EngineError::new("stackExists", "La carpeta de esta pila ya está ocupada."));
    }
    config_path(&destination)?;
    // Keep the staging area on the same volume and invisible to the stack inventory.
    let work = stacks.join(format!(".install-{}", uuid::Uuid::new_v4().simple()));
    private_directory(&work)?;
    let stage = Stage(work);
    if let Err(mut error) = prepare(&stage.0, &destination, catalog).await {
        if fs::remove_dir_all(&stage.0).is_err() {
            error.message.push_str(&format!(" Quedó una carpeta temporal privada en {}.", stage.0.display()));
        }
        return Err(error);
    }
    Ok(())
}

struct Stage(PathBuf);

impl Drop for Stage {
    fn drop(&mut self) { let _ = fs::remove_dir_all(&self.0); }
}

async fn prepare(stack: &Path, destination: &Path, catalog: Catalog) -> Result<()> {
    let downloads = stack.join("downloads");
    fs::create_dir(&downloads)?;
    let client = reqwest::Client::builder().https_only(true)
        .redirect(reqwest::redirect::Policy::none())
        .connect_timeout(Duration::from_secs(20)).timeout(Duration::from_secs(300))
        .build().map_err(|_| EngineError::new("download", "No se pudo preparar la descarga HTTPS."))?;
    for (name, package) in [("apache", &catalog.apache), ("php", &catalog.php), ("mariadb", &catalog.mariadb)] {
        let archive = downloads.join(format!("{name}.zip"));
        download(&client, name, package, &archive).await?;
        let unpacked = downloads.join(name);
        let (zip, unpack) = (archive.clone(), unpacked.clone());
        tokio::task::spawn_blocking(move || extract(&zip, &unpack)).await
            .map_err(|_| EngineError::new("archive", "Se interrumpió la extracción."))??;
        fs::remove_file(archive)?;
        let component = stack.join(name);
        if let Some(directory) = &package.directory {
            fs::rename(unpacked.join(directory), &component)?;
            // Apache Lounge includes distribution notes outside Apache24.
            if name == "apache" {
                fs::rename(unpacked, component.join("distribution"))?;
            } else {
                fs::remove_dir(unpacked)?;
            }
        } else {
            fs::rename(unpacked, component)?;
        }
    }
    fs::remove_dir(downloads)?;

    configure_stack(stack, destination).await?;
    let metadata = Stack {
        id: catalog.id, php: catalog.php.version, apache: catalog.apache.version,
        mariadb: catalog.mariadb.version, managed: true,
    };
    let encoded = serde_json::to_vec_pretty(&metadata)
        .map_err(|_| EngineError::new("invalidStack", "No se pudo registrar la pila."))?;
    fs::write(stack.join("stack.json"), encoded)?;
    // On Windows a directory rename fails if the destination already exists.
    fs::rename(stack, destination)?;
    Ok(())
}

async fn download(client: &reqwest::Client, name: &str, package: &Package, target: &Path) -> Result<()> {
    let error = || EngineError::new("download", format!("No se pudo descargar {name} desde el catálogo Windows."));
    let mut response = client.get(&package.url).send().await.map_err(|_| error())?;
    if matches!(response.status().as_u16(), 404 | 410) {
        if let Some(url) = &package.archive_url {
            response = client.get(url).send().await.map_err(|_| error())?;
        }
    }
    if response.status() != reqwest::StatusCode::OK { return Err(error()); }
    let integrity = || EngineError::new("integrity", format!("Tamaño o SHA-256 incorrecto para {name}."));
    if response.content_length().is_some_and(|size| size != package.bytes) {
        return Err(integrity());
    }
    let mut file = File::create_new(target)?;
    let mut hash = Sha256::new();
    let mut size = 0;
    while let Some(chunk) = response.chunk().await.map_err(|_| error())? {
        size += chunk.len() as u64;
        if size > package.bytes { return Err(integrity()); }
        hash.update(&chunk);
        file.write_all(&chunk)?;
    }
    let sha256: String = hash.finalize().iter().map(|byte| format!("{byte:02x}")).collect();
    if size != package.bytes || sha256 != package.sha256 {
        return Err(integrity());
    }
    Ok(())
}

fn extract(archive: &Path, target: &Path) -> Result<()> {
    let invalid = || EngineError::new("archive", "ZIP dañado, ruta insegura o límite de extracción superado.");
    let mut zip = zip::ZipArchive::new(File::open(archive)?).map_err(|_| invalid())?;
    if zip.len() > MAX_ENTRIES { return Err(invalid()); }
    fs::create_dir(target)?;
    let mut total = 0;
    for index in 0..zip.len() {
        let mut entry = zip.by_index(index).map_err(|_| invalid())?;
        let name = entry.name().trim_end_matches(['/', '\\']);
        if !name.split(['/', '\\']).all(valid_component) {
            return Err(invalid());
        }
        let path = target.join(name);
        let kind = entry.unix_mode().unwrap_or(0) & 0o170000;
        if entry.is_dir() {
            if !matches!(kind, 0 | 0o040000) || entry.size() != 0 { return Err(invalid()); }
            fs::create_dir_all(path)?;
            continue;
        }
        let size = entry.size();
        if !matches!(kind, 0 | 0o100000) || size > MAX_EXTRACTED - total {
            return Err(invalid());
        }
        fs::create_dir_all(path.parent().ok_or_else(invalid)?)?;
        let mut file = File::create_new(path)?;
        if io::copy(&mut (&mut entry).take(size + 1), &mut file)? != size {
            return Err(invalid());
        }
        total += size;
    }
    Ok(())
}

fn valid_component(name: &str) -> bool {
    if name.is_empty() || name.ends_with(['.', ' '])
        || name.chars().any(|c| c.is_control() || "<>:\"|?*".contains(c)) {
        return false;
    }
    let stem = name.split('.').next().unwrap_or("").trim_end().to_ascii_uppercase();
    if matches!(stem.as_str(), "CON" | "PRN" | "AUX" | "NUL" | "CONIN$" | "CONOUT$") {
        return false;
    }
    !stem.strip_prefix("COM").or_else(|| stem.strip_prefix("LPT"))
        .is_some_and(|suffix| matches!(suffix, "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" | "¹" | "²" | "³"))
}

fn exists(path: &Path) -> Result<bool> {
    match fs::symlink_metadata(path) {
        Ok(_) => Ok(true),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(error) => Err(error.into()),
    }
}

pub(super) fn stack_directory(root: &Path, create: bool) -> Result<PathBuf> {
    if !root.is_absolute() {
        return Err(EngineError::new("environment", "No se encuentra LOCALAPPDATA de este usuario."));
    }
    let stacks = root.join("stacks");
    for path in stacks.ancestors().collect::<Vec<_>>().into_iter().rev() {
        match fs::symlink_metadata(path) {
            Ok(metadata) if metadata.is_dir() && !is_reparse(&metadata) => {}
            Ok(_) => return Err(EngineError::new("invalidStackPath", "La ruta de pilas contiene una redirección o un archivo.")),
            Err(error) if error.kind() == io::ErrorKind::NotFound && (path == root || path == stacks) => {
                if create { fs::create_dir(path)?; }
            }
            Err(error) => return Err(error.into()),
        }
    }
    Ok(stacks)
}

pub(super) fn is_reparse(metadata: &fs::Metadata) -> bool {
    metadata.file_attributes() & FILE_ATTRIBUTE_REPARSE_POINT != 0
}

fn wide(text: &OsStr) -> Vec<u16> {
    text.encode_wide().chain([0]).collect()
}

fn require_acl_support(path: &Path) -> Result<()> {
    let path = wide(path.as_os_str());
    let mut volume = [0u16; 260];
    let mut flags = 0;
    unsafe {
        if GetVolumePathNameW(path.as_ptr(), volume.as_mut_ptr(), volume.len() as u32) == 0
            || GetVolumeInformationW(volume.as_ptr(), std::ptr::null_mut(), 0, std::ptr::null_mut(),
                std::ptr::null_mut(), &mut flags, std::ptr::null_mut(), 0) == 0 {
            return Err(io::Error::last_os_error().into());
        }
    }
    if flags & FILE_PERSISTENT_ACLS == 0 {
        return Err(EngineError::new("invalidStackVolume", "El disco de la pila no admite permisos privados de Windows."));
    }
    Ok(())
}

// Supply a protected DACL at creation time so credentials never inherit a broad ACL.
fn private_directory(path: &Path) -> Result<()> {
    let path = wide(path.as_os_str());
    let sid = current_user_sid()?;
    let descriptor = wide(OsStr::new(&format!("O:{sid}D:P(A;OICI;FA;;;{sid})(A;OICI;FA;;;SY)")));
    unsafe {
        let mut security = std::ptr::null_mut();
        if ConvertStringSecurityDescriptorToSecurityDescriptorW(
            descriptor.as_ptr(), 1, &mut security, std::ptr::null_mut(),
        ) == 0 {
            return Err(io::Error::last_os_error().into());
        }
        let attributes = SECURITY_ATTRIBUTES {
            nLength: std::mem::size_of::<SECURITY_ATTRIBUTES>() as u32,
            lpSecurityDescriptor: security, bInheritHandle: 0,
        };
        let created = CreateDirectoryW(path.as_ptr(), &attributes);
        let error = (created == 0).then(io::Error::last_os_error);
        LocalFree(security);
        error.map_or(Ok(()), |error| Err(error.into()))
    }
}

fn current_user_sid() -> Result<String> {
    unsafe {
        let mut token = std::ptr::null_mut();
        if OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mut token) == 0 {
            return Err(io::Error::last_os_error().into());
        }
        let mut length = 0;
        GetTokenInformation(token, TokenUser, std::ptr::null_mut(), 0, &mut length);
        let mut buffer = vec![0usize; (length as usize).div_ceil(std::mem::size_of::<usize>())];
        let read = GetTokenInformation(token, TokenUser, buffer.as_mut_ptr().cast(), length, &mut length);
        let error = (read == 0).then(io::Error::last_os_error);
        CloseHandle(token);
        if let Some(error) = error { return Err(error.into()); }
        let user = &*buffer.as_ptr().cast::<TOKEN_USER>();
        let mut sid = std::ptr::null_mut();
        if ConvertSidToStringSidW(user.User.Sid, &mut sid) == 0 {
            return Err(io::Error::last_os_error().into());
        }
        let length = (0..).take_while(|&index| *sid.add(index) != 0).count();
        let value = String::from_utf16_lossy(std::slice::from_raw_parts(sid, length));
        LocalFree(sid.cast());
        Ok(value)
    }
}

fn require_runtime(catalog: &Catalog) -> Result<()> {
    let key = wide(OsStr::new(r"SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64"));
    let found = [RRF_SUBKEY_WOW6464KEY, RRF_SUBKEY_WOW6432KEY].into_iter().any(|view| {
        let read = |name| {
            let name = wide(OsStr::new(name));
            let mut value = 0u32;
            let mut size = std::mem::size_of::<u32>() as u32;
            let status = unsafe { RegGetValueW(HKEY_LOCAL_MACHINE, key.as_ptr(), name.as_ptr(),
                RRF_RT_REG_DWORD | view, std::ptr::null_mut(), (&mut value as *mut u32).cast(), &mut size) };
            (status == ERROR_SUCCESS).then_some(value)
        };
        match (read("Installed"), read("Major"), read("Minor"), read("Bld")) {
            (Some(1), Some(major), Some(minor), Some(build)) => (major, minor, build) >= catalog.visual_cpp_minimum,
            _ => false,
        }
    });
    if found { return Ok(()); }
    let (major, minor, build) = catalog.visual_cpp_minimum;
    Err(EngineError::new("visualCppMissing",
        format!("Instala Microsoft Visual C++ Redistributable x64 {major}.{minor}.{build} o posterior y vuelve a consultar.")))
}

fn config_path(path: &Path) -> Result<String> {
    path.to_str().filter(|value| !value.chars().any(|c| c.is_control() || matches!(c, '"' | '$' | '%' | '!')))
        .map(|value| value.replace('\\', "/"))
        .ok_or_else(|| EngineError::new("invalidStackPath", "LOCALAPPDATA contiene caracteres incompatibles con la configuración de la pila."))
}

async fn configure_stack(stack: &Path, destination: &Path) -> Result<()> {
    for directory in ["conf", "logs", "htdocs", "tmp"] {
        fs::create_dir(stack.join(directory))?;
    }
    fs::write(stack.join("htdocs/index.php"),
        "<?php header('Content-Type: text/plain; charset=UTF-8'); echo 'Nexum · PHP ', PHP_VERSION;\n")?;
    write_web_config(stack, stack)?;
    let mut apache = WindowsEngine::apache_command(stack);
    apache.arg("-t");
    if process::capture(apache, 20).await?.code != 0 {
        return Err(EngineError::new("apacheConfiguration", "Apache no pudo cargar la configuración de PHP. Revisa compatibilidad y runtime Visual C++."));
    }
    write_web_config(stack, destination)?;
    initialize_database(stack, destination).await
}

fn write_web_config(stack: &Path, paths: &Path) -> Result<()> {
    let paths = config_path(paths)?;
    fs::write(stack.join("conf/httpd.conf"), format!(r#"
ServerRoot "{paths}/apache"
DefaultRuntimeDir "{paths}/tmp"
Listen 127.0.0.1:{HTTP_PORT}
ServerName 127.0.0.1:{HTTP_PORT}
PidFile "{paths}/logs/httpd.pid"
ErrorLog "{paths}/logs/httpd-error.log"
LoadModule authz_core_module modules/mod_authz_core.so
LoadModule authz_host_module modules/mod_authz_host.so
LoadModule dir_module modules/mod_dir.so
LoadModule mime_module modules/mod_mime.so
LoadModule rewrite_module modules/mod_rewrite.so
TypesConfig conf/mime.types
LoadFile "{paths}/php/php8ts.dll"
LoadModule php_module "{paths}/php/php8apache2_4.dll"
PHPIniDir "{paths}/php"
DirectoryIndex index.php index.html
DocumentRoot "{paths}/htdocs"
<Directory />
    Require all denied
</Directory>
<Directory "{paths}/htdocs">
    Options -Indexes
    AllowOverride None
    Require local
    <FilesMatch "(?i)\.php$">
        SetHandler application/x-httpd-php
    </FilesMatch>
</Directory>
"#))?;
    fs::write(stack.join("php/php.ini"), format!(r#"
extension_dir="{paths}/php/ext"
extension=curl
extension=gd
extension=intl
extension=mbstring
extension=mysqli
extension=openssl
extension=pdo_mysql
extension=zip
date.timezone=UTC
session.save_path="{paths}/tmp"
upload_tmp_dir="{paths}/tmp"
log_errors=On
error_log="{paths}/logs/php.log"
display_errors=Off
expose_php=Off
mysqli.default_port={DB_PORT}
"#))?;
    Ok(())
}

async fn initialize_database(stack: &Path, destination: &Path) -> Result<()> {
    let bin = stack.join("mariadb/bin");
    let installer = bin.join("mariadb-install-db.exe");
    let installer = if installer.is_file() { installer } else { bin.join("mysql_install_db.exe") };
    let mut command = WindowsEngine::command(&installer);
    command.current_dir(stack).args(["--datadir=data", "--skip-networking", "--silent"]);
    if process::capture(command, 180).await?.code != 0 {
        return Err(EngineError::new("databaseInit", "No se pudo inicializar el directorio de MariaDB."));
    }

    // The launcher only accepts --password on its command line. Apply credentials
    // via stdin to the offline bootstrap process before any listener can be enabled.
    let password = format!("{}{}", uuid::Uuid::new_v4().simple(), uuid::Uuid::new_v4().simple());
    let sql = format!("DELETE FROM mysql.global_priv WHERE User = '';\n\
        UPDATE mysql.global_priv SET Priv = JSON_SET(JSON_REMOVE(Priv, '$.auth_or'), \
        '$.plugin', 'mysql_native_password', '$.authentication_string', PASSWORD('{password}')) WHERE User = 'root';\n\
        -- end.");
    let mut command = WindowsEngine::command(&bin.join("mariadbd.exe"));
    command.current_dir(stack).args(["--no-defaults", "--bootstrap", "--skip-networking", "--skip-log-bin",
        "--general-log=0", "--old-passwords=0", "--console"])
        .arg(format!("--basedir={}", config_path(&stack.join("mariadb"))?))
        .arg(format!("--datadir={}", config_path(&stack.join("data"))?));
    if process::capture_with_input(command, 120, sql.as_bytes()).await?.code != 0 {
        return Err(EngineError::new("databaseCredentials", "No se pudieron configurar las credenciales privadas de MariaDB."));
    }
    fs::remove_file(stack.join("data/my.ini"))?;
    let paths = config_path(destination)?;
    fs::write(stack.join("conf/my.ini"), format!(r#"[mariadbd]
basedir="{paths}/mariadb"
datadir="{paths}/data"
tmpdir="{paths}/tmp"
pid-file="{paths}/logs/mariadb.pid"
bind-address=127.0.0.1
port={DB_PORT}
local-infile=0
"#))?;
    fs::write(stack.join("conf/client.ini"), format!(
        "[client]\nprotocol=tcp\nhost=127.0.0.1\nport={DB_PORT}\nuser=root\npassword={password}\n"
    ))?;
    Ok(())
}
