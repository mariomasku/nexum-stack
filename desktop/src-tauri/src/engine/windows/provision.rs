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
pub(super) const PHPMYADMIN_DIRECTORY: &str = "phpmyadmin";
const MAX_EXTRACTED: u64 = 1024 * 1024 * 1024;
const MAX_ENTRIES: usize = 30_000;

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
    phpmyadmin: Package,
    perl: Package,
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

pub(super) fn phpmyadmin_version(stack: &Path) -> Result<Option<String>> {
    let component = stack.join(PHPMYADMIN_DIRECTORY);
    if !exists(&component)? { return Ok(None); }
    for (path, directory) in [(component.clone(), true), (component.join("www"), true),
        (component.join("ini"), true), (component.join("tmp"), true),
        (component.join("httpd.conf"), false), (component.join("ini/phpmyadmin.ini"), false),
        (component.join("www/config.inc.php"), false), (component.join("www/index.php"), false),
        (component.join("version"), false)] {
        match fs::symlink_metadata(path) {
            Ok(metadata) if !is_reparse(&metadata)
                && (if directory { metadata.is_dir() } else { metadata.is_file() }) => {}
            Ok(_) => return Err(EngineError::new("invalidComponent", "La carpeta de phpMyAdmin contiene una ruta no válida.")),
            Err(error) if error.kind() == io::ErrorKind::NotFound => {
                return Err(EngineError::new("invalidComponent", "La carpeta de phpMyAdmin existe, pero la instalación está incompleta."));
            }
            Err(error) => return Err(error.into()),
        }
    }
    let version = fs::read_to_string(component.join("version"))?;
    Ok(Some(super::identifier(version.trim())?.to_owned()))
}

pub(super) fn phpmyadmin_options(command: &mut tokio::process::Command, component: &Path) -> Result<()> {
    let config = config_path(&component.join("httpd.conf"))?;
    command.arg("-c").arg(format!("Include \"{config}\""))
        .env("PHP_INI_SCAN_DIR", component.join("ini"));
    Ok(())
}

pub(super) async fn install_phpmyadmin(stack: &Path, php: &str) -> Result<String> {
    let catalog = catalog()?;
    if php != catalog.php.version {
        return Err(EngineError::new("unsupportedPhp", "Este paquete de phpMyAdmin está preparado para la pila PHP del catálogo Windows."));
    }
    let package = catalog.phpmyadmin;
    let destination = stack.join(PHPMYADMIN_DIRECTORY);
    config_path(&destination)?;
    if exists(&destination)? {
        return Err(EngineError::new("componentExists", "La carpeta de phpMyAdmin ya está ocupada."));
    }
    require_acl_support(stack)?;
    let work = stack.join(format!(".install-phpmyadmin-{}", uuid::Uuid::new_v4().simple()));
    private_directory(&work)?;
    let stage = Stage(work);
    let result = prepare_phpmyadmin(stack, &stage.0, &destination, &package).await;
    if let Err(mut error) = result {
        if fs::remove_dir_all(&stage.0).is_err() {
            error.message.push_str(&format!(" Quedó una carpeta temporal privada en {}.", stage.0.display()));
        }
        return Err(error);
    }
    Ok(package.version)
}

async fn prepare_phpmyadmin(stack: &Path, work: &Path, destination: &Path, package: &Package) -> Result<()> {
    let archive = work.join("phpmyadmin.zip");
    let unpacked = work.join("unpacked");
    download(&download_client()?, "phpMyAdmin", package, &archive).await?;
    extract_package(&archive, &unpacked).await?;
    let directory = package.directory.as_deref()
        .ok_or_else(|| EngineError::new("invalidCatalog", "Falta la carpeta de phpMyAdmin en el catálogo."))?;
    let www = work.join("www");
    fs::rename(unpacked.join(directory), &www)?;
    fs::remove_dir(unpacked)?;
    fs::remove_file(archive)?;
    if !www.join("index.php").is_file() || !www.join("vendor/autoload.php").is_file() {
        return Err(EngineError::new("invalidComponent", "El paquete de phpMyAdmin no contiene la aplicación completa."));
    }
    crate::native_task::critical("Configurando phpMyAdmin y registrando el componente.")?;
    fs::create_dir(work.join("tmp"))?;
    fs::create_dir(work.join("ini"))?;
    fs::write(work.join("ini/phpmyadmin.ini"), "extension=sodium\n")?;
    let secret = format!("{}{}", uuid::Uuid::new_v4().simple(), uuid::Uuid::new_v4().simple());
    File::create_new(www.join("config.inc.php"))?.write_all(format!(r#"<?php
$cfg['blowfish_secret'] = hex2bin('{secret}');
$cfg['TempDir'] = dirname(__DIR__) . '/tmp';
$cfg['AllowArbitraryServer'] = false;
$cfg['LoginCookieRecall'] = false;
$cfg['Servers'][1]['host'] = '127.0.0.1';
$cfg['Servers'][1]['port'] = '{DB_PORT}';
$cfg['Servers'][1]['auth_type'] = 'cookie';
$cfg['Servers'][1]['AllowNoPassword'] = false;
"#).as_bytes())?;

    write_phpmyadmin_apache_config(work, work)?;
    let mut apache = WindowsEngine::apache_command(stack);
    phpmyadmin_options(&mut apache, work)?;
    apache.arg("-t");
    if process::capture(apache, 20).await?.code != 0 {
        return Err(EngineError::new("apacheConfiguration", "Apache no aceptó la configuración local de phpMyAdmin."));
    }
    write_phpmyadmin_apache_config(work, destination)?;
    fs::write(work.join("version"), &package.version)?;
    fs::rename(work, destination)?;
    Ok(())
}

fn write_phpmyadmin_apache_config(work: &Path, component: &Path) -> Result<()> {
    let www = config_path(&component.join("www"))?;
    fs::write(work.join("httpd.conf"), format!(r#"
<IfModule !alias_module>
    LoadModule alias_module modules/mod_alias.so
</IfModule>
Alias "/phpmyadmin/" "{www}/"
<Directory "{www}">
    Options None
    AllowOverride None
    DirectoryIndex index.php
    AddType text/javascript .mjs
    Require all denied
    <FilesMatch "(?i)\.php$">
        SetHandler application/x-httpd-php
    </FilesMatch>
</Directory>
<LocationMatch "^/phpmyadmin/(?:$|(?:index|url)\.php$|js/messages\.php$|favicon\.ico$|(?:js|themes)/[a-zA-Z0-9_./-]+\.(?:m?js|json|css|gif|png|svg|jpe?g|ico|webp|woff2?|ttf|eot|map)$)">
    <RequireAll>
        Require ip 127.0.0.1
        Require expr "%{{HTTP_HOST}} == '127.0.0.1:{HTTP_PORT}'"
    </RequireAll>
</LocationMatch>
"#))?;
    Ok(())
}

async fn prepare(stack: &Path, destination: &Path, catalog: Catalog) -> Result<()> {
    let downloads = stack.join("downloads");
    fs::create_dir(&downloads)?;
    let client = download_client()?;
    for (name, package) in [("apache", &catalog.apache), ("php", &catalog.php), ("mariadb", &catalog.mariadb)] {
        let archive = downloads.join(format!("{name}.zip"));
        download(&client, name, package, &archive).await?;
        let unpacked = downloads.join(name);
        extract_package(&archive, &unpacked).await?;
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

    crate::native_task::critical("Configurando e inicializando la pila privada.")?;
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

fn download_client() -> Result<reqwest::Client> {
    reqwest::Client::builder().https_only(true)
        .redirect(reqwest::redirect::Policy::none())
        .connect_timeout(Duration::from_secs(20)).timeout(Duration::from_secs(300))
        .build().map_err(|_| EngineError::new("download", "No se pudo preparar la descarga HTTPS."))
}

pub(super) fn perl_version(stack: &Path) -> Result<Option<String>> {
    let component = stack.join("perl");
    if !exists(&component)? { return Ok(None); }
    for (path, directory) in [(component.clone(), true), (component.join("perl"), true),
        (component.join("perl/bin"), true), (component.join("perl/bin/perl.exe"), false),
        (component.join("nexum-version"), false)] {
        let metadata = fs::symlink_metadata(path)?;
        if is_reparse(&metadata) || (if directory { !metadata.is_dir() } else { !metadata.is_file() }) {
            return Err(EngineError::new("invalidComponent", "La instalación de Perl contiene una ruta no válida."));
        }
    }
    let version = fs::read_to_string(component.join("nexum-version"))?;
    Ok(Some(super::identifier(version.trim())?.to_owned()))
}

pub(super) async fn install_perl(stack: &Path) -> Result<String> {
    let package = catalog()?.perl;
    let destination = stack.join("perl");
    if exists(&destination)? {
        return Err(EngineError::new("componentExists", "La carpeta de Perl ya está ocupada."));
    }
    config_path(&destination)?;
    require_acl_support(stack)?;
    let work = stack.join(format!(".install-perl-{}", uuid::Uuid::new_v4().simple()));
    private_directory(&work)?;
    let stage = Stage(work);
    let result = prepare_perl(stack, &stage.0, &destination, &package).await;
    if let Err(mut error) = result {
        if fs::remove_dir_all(&stage.0).is_err() {
            error.message.push_str(&format!(" Quedó una carpeta temporal privada en {}.", stage.0.display()));
        }
        return Err(error);
    }
    Ok(package.version)
}

async fn prepare_perl(stack: &Path, work: &Path, destination: &Path, package: &Package) -> Result<()> {
    // GitHub release downloads redirect once to the release asset CDN.
    let client = reqwest::Client::builder().https_only(true)
        .redirect(reqwest::redirect::Policy::custom(|attempt| {
            if attempt.previous().len() == 1
                && attempt.previous()[0].host_str() == Some("github.com")
                && attempt.url().host_str() == Some("release-assets.githubusercontent.com")
                && attempt.url().scheme() == "https"
                && attempt.url().username().is_empty() && attempt.url().password().is_none() {
                attempt.follow()
            } else { attempt.stop() }
        }))
        .connect_timeout(Duration::from_secs(20)).timeout(Duration::from_secs(600))
        .build().map_err(|_| EngineError::new("download", "No se pudo preparar la descarga de Perl."))?;
    let archive = work.join("perl.zip");
    download(&client, "Strawberry Perl", package, &archive).await?;
    let extracted = work.join("distribution");
    extract_package(&archive, &extracted).await?;
    let binary = extracted.join("perl/bin/perl.exe");
    if !binary.is_file() || !extracted.join("c/bin").is_dir() {
        return Err(EngineError::new("invalidComponent", "El paquete portable de Perl está incompleto."));
    }
    crate::native_task::critical("Verificando Perl y configurando CGI local.")?;
    // No batch launcher: use the verified interpreter with a private environment.
    let mut command = WindowsEngine::command(&binary);
    command.current_dir(&extracted).env_remove("PERL5OPT").env_remove("PERL5LIB")
        .env_remove("PERLLIB").env_remove("PERL_LOCAL_LIB_ROOT")
        .args(["-e", "print $^V"]);
    let search = std::env::join_paths([extracted.join("perl/bin"), extracted.join("c/bin")])
        .map_err(|_| EngineError::new("invalidStackPath", "La ruta de Perl no es válida."))?;
    command.env("PATH", search);
    let output = process::capture(command, 30).await?;
    let runtime_version = package.version.rsplit_once('.').map(|(version, _)| format!("v{version}"))
        .ok_or_else(|| EngineError::new("invalidCatalog", "La versión de Strawberry Perl no es válida."))?;
    if output.code != 0 || output.text.trim() != runtime_version {
        return Err(EngineError::new("componentVersion", "El intérprete Perl no devolvió la versión del catálogo."));
    }
    fs::create_dir(extracted.join("cgi-bin"))?;
    let interpreter = config_path(&destination.join("perl/bin/perl.exe"))?;
    fs::write(extracted.join("cgi-bin/nexum.cgi"), format!(
        "#!\"{interpreter}\"\nuse strict;\nuse warnings;\nprint \"Content-Type: text/plain; charset=UTF-8\\r\\n\\r\\n\";\nprint \"Nexum Perl $^V\\n\";\n"
    ))?;
    write_perl_config(&extracted, &extracted)?;
    let mut apache = WindowsEngine::apache_command(stack);
    perl_options(&mut apache, &extracted)?;
    apache.arg("-t");
    if process::capture(apache, 20).await?.code != 0 {
        return Err(EngineError::new("apacheConfiguration", "Apache no aceptó la configuración CGI de Perl."));
    }
    write_perl_config(&extracted, destination)?;
    fs::write(extracted.join("nexum-version"), &package.version)?;
    fs::remove_file(archive)?;
    // Publish the whole private directory only after version verification.
    fs::rename(extracted, destination)?;
    Ok(())
}

pub(super) fn perl_options(command: &mut tokio::process::Command, component: &Path) -> Result<()> {
    let config = config_path(&component.join("httpd.conf"))?;
    command.arg("-c").arg(format!("Include \"{config}\""));
    let inherited = command.as_std().get_envs().find_map(|(name, value)| {
        if name == OsStr::new("PATH") { value.map(|value| value.to_owned()) } else { None }
    }).unwrap_or_else(|| std::env::var_os("PATH").unwrap_or_default());
    let paths = [component.join("perl/bin"), component.join("c/bin")];
    let search = std::env::join_paths(paths.into_iter().chain(std::env::split_paths(&inherited)))
        .map_err(|_| EngineError::new("invalidStackPath", "La ruta del intérprete Perl no es válida."))?;
    command.env("PATH", search);
    Ok(())
}

fn write_perl_config(work: &Path, component: &Path) -> Result<()> {
    let scripts = config_path(&component.join("cgi-bin"))?;
    fs::write(work.join("httpd.conf"), format!(r#"
<IfModule !alias_module>
    LoadModule alias_module modules/mod_alias.so
</IfModule>
<IfModule !cgi_module>
    LoadModule cgi_module modules/mod_cgi.so
</IfModule>
ScriptAlias "/cgi-bin/" "{scripts}/"
<Directory "{scripts}">
    Options +ExecCGI -Indexes
    AllowOverride None
    ScriptInterpreterSource Script
    <RequireAll>
        Require ip 127.0.0.1
        Require expr "%{{HTTP_HOST}} == '127.0.0.1:{HTTP_PORT}'"
    </RequireAll>
</Directory>
"#))?;
    Ok(())
}

async fn download(client: &reqwest::Client, name: &str, package: &Package, target: &Path) -> Result<()> {
    let error = || EngineError::new("download", format!("No se pudo descargar {name} desde el catálogo Windows."));
    crate::native_task::checkpoint()?;
    let message = format!("Descargando {name}");
    crate::native_task::progress(&message, Some(0));
    let mut response = crate::native_task::cancellable(async {
        client.get(&package.url).send().await.map_err(|_| error())
    }).await?;
    if matches!(response.status().as_u16(), 404 | 410) {
        if let Some(url) = &package.archive_url {
            response = crate::native_task::cancellable(async { client.get(url).send().await.map_err(|_| error()) }).await?;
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
    while let Some(chunk) = crate::native_task::cancellable(async { response.chunk().await.map_err(|_| error()) }).await? {
        size += chunk.len() as u64;
        if size > package.bytes { return Err(integrity()); }
        hash.update(&chunk);
        file.write_all(&chunk)?;
        crate::native_task::progress(&message, Some((size * 100 / package.bytes.max(1)).min(100) as u8));
    }
    let sha256: String = hash.finalize().iter().map(|byte| format!("{byte:02x}")).collect();
    if size != package.bytes || sha256 != package.sha256 {
        return Err(integrity());
    }
    Ok(())
}

async fn extract_package(archive: &Path, target: &Path) -> Result<()> {
    let (archive, target, control) = (archive.to_path_buf(), target.to_path_buf(), crate::native_task::current());
    tokio::task::spawn_blocking(move || extract_controlled(&archive, &target, control.as_ref())).await
        .map_err(|_| EngineError::new("archive", "Se interrumpió la extracción."))?
}

#[cfg(test)]
fn extract(archive: &Path, target: &Path) -> Result<()> {
    extract_controlled(archive, target, None)
}

fn extract_controlled(archive: &Path, target: &Path, control: Option<&crate::native_task::Control>) -> Result<()> {
    let invalid = || EngineError::new("archive", "ZIP dañado, ruta insegura o límite de extracción superado.");
    let mut zip = zip::ZipArchive::new(File::open(archive)?).map_err(|_| invalid())?;
    if zip.len() > MAX_ENTRIES { return Err(invalid()); }
    fs::create_dir(target)?;
    let mut total = 0;
    let entries = zip.len();
    for index in 0..entries {
        if let Some(control) = control {
            control.check()?;
            control.progress("Extrayendo paquete verificado", Some((index * 100 / entries.max(1)) as u8));
        }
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
        let mut reader = (&mut entry).take(size + 1);
        let mut buffer = [0u8; 64 * 1024];
        let mut copied = 0u64;
        loop {
            if let Some(control) = control { control.check()?; }
            let count = reader.read(&mut buffer)?;
            if count == 0 { break; }
            file.write_all(&buffer[..count])?;
            copied += count as u64;
        }
        if copied != size {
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

pub(super) fn require_acl_support(path: &Path) -> Result<()> {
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
pub(super) fn private_directory(path: &Path) -> Result<()> {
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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{engine::Engine, model::{Operation, StackAction}};

    #[tokio::test]
    #[ignore = "Descarga y arranca los componentes en un perfil descartable. Requiere red y puertos libres."]
    async fn windows_stack_serves_php_and_stops() {
        for port in [HTTP_PORT, DB_PORT] {
            std::net::TcpListener::bind((std::net::Ipv4Addr::LOCALHOST, port)).unwrap();
        }
        let root = std::env::temp_dir().join(format!("nexum-w01-{}", uuid::Uuid::new_v4().simple()));
        private_directory(&root).unwrap();
        let profile = Stage(root);
        let id = catalog().unwrap().id;
        let destination = profile.0.join("stacks").join(&id);
        let engine = WindowsEngine { root: profile.0.clone(), runtime: Default::default() };
        let result = async {
            engine.execute_native(Operation::InstallNativeStack { id: id.clone() }).await?;
            if engine.active()?.is_some() {
                return Err(EngineError::new("probe", "La instalación activó la pila automáticamente."));
            }
            engine.execute_native(Operation::Activate { version: id }).await?;
            if std::env::var_os("NEXUM_VALIDATE_PHPMYADMIN").is_some() {
                engine.execute_native(Operation::InstallPhpMyAdmin { version: catalog()?.id }).await?;
            }
            engine.execute_native(Operation::Stack { action: StackAction::Start }).await?;
            if std::env::var_os("NEXUM_VALIDATE_PHPMYADMIN").is_some() {
                let mut probe = WindowsEngine::command(Path::new("python"));
                probe.arg(Path::new(env!("CARGO_MANIFEST_DIR")).join("../scripts/phpmyadmin-probe.py"));
                let credentials = fs::read(destination.join("conf/client.ini"))?;
                let output = process::capture_with_input(probe, 60, &credentials).await?;
                if output.code != 0 {
                    return Err(EngineError::new("probe", output.text));
                }
            }
            let http = reqwest::Client::builder().no_proxy().timeout(Duration::from_secs(10)).build()
                .map_err(|error| EngineError::new("probe", error.to_string()))?;
            let response = http.get(format!("http://127.0.0.1:{HTTP_PORT}/")).send().await
                .and_then(reqwest::Response::error_for_status)
                .map_err(|error| EngineError::new("probe", error.to_string()))?;
            let page = response.text().await.map_err(|error| EngineError::new("probe", error.to_string()))?;
            if !page.starts_with("Nexum · PHP ") {
                return Err(EngineError::new("probe", "Apache no ejecutó la página PHP."));
            }
            let binary = destination.join("mariadb/bin/mariadb.exe");
            let mut client = WindowsEngine::command(&binary);
            client.arg(format!("--defaults-file={}", destination.join("conf/client.ini").display()))
                .args(["--batch", "--skip-column-names", "--execute=SELECT 1"]);
            let response = process::capture(client, 10).await?;
            if response.code != 0 || response.text.trim() != "1" {
                return Err(EngineError::new("probe", "MariaDB no autenticó con el fichero privado."));
            }
            let mut client = WindowsEngine::command(&binary);
            client.args(["--no-defaults", "--protocol=tcp", "--host=127.0.0.1", "--user=root", "--execute=SELECT 1"])
                .arg(format!("--port={DB_PORT}"));
            if process::capture(client, 10).await?.code == 0 {
                return Err(EngineError::new("probe", "MariaDB aceptó root sin contraseña."));
            }
            Ok(())
        }.await;
        let shutdown = engine.shutdown().await;
        drop(engine);
        result.unwrap();
        shutdown.unwrap();
        for port in [HTTP_PORT, DB_PORT] {
            assert!(std::net::TcpStream::connect((std::net::Ipv4Addr::LOCALHOST, port)).is_err());
        }
    }

    #[tokio::test]
    #[ignore = "Descarga los tres ZIP oficiales para comprobar el catálogo. Requiere red."]
    async fn windows_catalog_downloads_and_extracts() {
        let catalog = catalog().unwrap();
        let client = download_client().unwrap();
        let work = std::env::temp_dir().join(format!("nexum-w01-{}", uuid::Uuid::new_v4().simple()));
        private_directory(&work).unwrap();
        let stage = Stage(work);
        for (name, package, executable) in [
            ("apache", &catalog.apache, "bin/httpd.exe"),
            ("php", &catalog.php, "php8apache2_4.dll"),
            ("mariadb", &catalog.mariadb, "bin/mariadbd.exe"),
        ] {
            let archive = stage.0.join(format!("{name}.zip"));
            let extracted = stage.0.join(name);
            download(&client, name, package, &archive).await.unwrap();
            extract(&archive, &extracted).unwrap();
            let component = package.directory.as_ref().map_or_else(|| extracted.clone(), |directory| extracted.join(directory));
            assert!(component.join(executable).is_file(), "{name}: falta {executable}");
        }
        fs::remove_dir_all(&stage.0).unwrap();
    }

    #[tokio::test]
    #[ignore = "Descarga MariaDB e inicializa un directorio descartable sin escucha. Requiere red."]
    async fn windows_mariadb_initializes_without_listener() {
        let package = catalog().unwrap().mariadb;
        let client = download_client().unwrap();
        let work = std::env::temp_dir().join(format!("nexum-w01-{}", uuid::Uuid::new_v4().simple()));
        private_directory(&work).unwrap();
        let stage = Stage(work);
        let archive = stage.0.join("mariadb.zip");
        let extracted = stage.0.join("archive");
        download(&client, "mariadb", &package, &archive).await.unwrap();
        extract(&archive, &extracted).unwrap();
        fs::rename(extracted.join(package.directory.unwrap()), stage.0.join("mariadb")).unwrap();
        for directory in ["conf", "logs", "tmp"] {
            fs::create_dir(stage.0.join(directory)).unwrap();
        }
        initialize_database(&stage.0, &stage.0).await.unwrap();
        assert!(stage.0.join("data/mysql/global_priv.MAD").is_file());
        assert!(!stage.0.join("data/my.ini").exists());
        let config = fs::read_to_string(stage.0.join("conf/my.ini")).unwrap();
        assert!(config.contains("bind-address=127.0.0.1"));
        let client = fs::read_to_string(stage.0.join("conf/client.ini")).unwrap();
        assert!(client.lines().any(|line| line.strip_prefix("password=").is_some_and(|value| value.len() == 64)));
        fs::remove_dir_all(&stage.0).unwrap();
    }

    #[test]
    fn windows_zip_rejects_reserved_components() {
        for name in ["..", ".", "", "aux.txt", "COM¹.dat", "file:stream", "dir. ", "dir.", "a\0b"] {
            assert!(!valid_component(name), "{name:?}");
        }
        for name in ["bin", "php8apache2_4.dll", "referencia técnica.txt"] {
            assert!(valid_component(name), "{name:?}");
        }
    }
}
