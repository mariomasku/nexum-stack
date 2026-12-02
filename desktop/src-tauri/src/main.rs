#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod engine;
mod model;
mod process;
mod protocol;
mod tasks;

use std::sync::{Arc, atomic::{AtomicBool, Ordering}};
use tauri::{Emitter, Manager};
use tauri_plugin_opener::OpenerExt;
use model::*;

struct AppState {
    engine: Arc<dyn engine::Engine>,
    tasks: tasks::Tasks,
    closing: AtomicBool,
    queries: tokio::sync::Semaphore,
}

#[tauri::command]
async fn diagnose(state: tauri::State<'_, AppState>) -> Result<Diagnostic> {
    state.engine.diagnose().await
}

#[tauri::command]
async fn query_engine(query: Query, state: tauri::State<'_, AppState>) -> Result<QueryResult> {
    let _permit = state.queries.acquire().await.map_err(|_| EngineError::new("closed", "Aplicación cerrándose."))?;
    state.engine.query(query).await
}

#[tauri::command]
fn start_operation(operation: Operation, app: tauri::AppHandle, state: tauri::State<'_, AppState>) -> Result<String> {
    if state.closing.load(Ordering::Acquire) {
        return Err(EngineError::new("closing", "Aplicación cerrándose."));
    }
    #[cfg(windows)]
    {
        let engine = state.engine.clone();
        state.tasks.start_native(app, async move { engine.execute_native(operation).await })
    }
    #[cfg(unix)]
    {
        let bridge = app.path().resolve("resources/unix_task.py", tauri::path::BaseDirectory::Resource)
            .map_err(|error| EngineError::new("resource", error.to_string()))?;
        let command = state.engine.task_command(operation, bridge)?;
        state.tasks.start(app, command)
    }
}

#[tauri::command]
async fn task_password(id: String, password: String, state: tauri::State<'_, AppState>) -> Result<()> {
    state.tasks.input(&id, Some(password)).await
}

#[tauri::command]
async fn cancel_task(id: String, state: tauri::State<'_, AppState>) -> Result<()> {
    #[cfg(windows)]
    { let _ = (id, state); Err(EngineError::new("notCancellable", "Esta operación nativa debe terminar su cierre seguro.")) }
    #[cfg(unix)]
    { state.tasks.input(&id, None).await }
}

#[tauri::command]
fn task_history(state: tauri::State<'_, AppState>) -> Vec<TaskEvent> { state.tasks.history() }

#[tauri::command]
fn open_web(address: String, app: tauri::AppHandle) -> Result<()> {
    let url = url::Url::parse(&address).map_err(|_| EngineError::new("invalidUrl", "Dirección no válida."))?;
    if !matches!(url.scheme(), "http" | "https") || !url.username().is_empty() || url.password().is_some() {
        return Err(EngineError::new("invalidUrl", "Solo se permiten direcciones HTTP/HTTPS sin credenciales."));
    }
    app.opener().open_url(url.as_str(), None::<&str>)
        .map_err(|error| EngineError::new("openFailed", error.to_string()))
}

fn request_shutdown(app: &tauri::AppHandle) {
    let state = app.state::<AppState>();
    if state.tasks.running() {
        let _ = app.emit("nexum:close-blocked", "Termina o cancela la tarea antes de cerrar.");
        return;
    }
    if state.closing.swap(true, Ordering::AcqRel) { return; }
    let app = app.clone();
    let engine = state.engine.clone();
    tauri::async_runtime::spawn(async move {
        match engine.shutdown().await {
            Ok(()) => app.exit(0),
            Err(error) => {
                app.state::<AppState>().closing.store(false, Ordering::Release);
                let _ = app.emit("nexum:close-blocked", error.message);
            }
        }
    });
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| {
            if let Some(window) = app.get_webview_window("main") {
                let _ = window.show();
                let _ = window.unminimize();
                let _ = window.set_focus();
            }
        }))
        .plugin(tauri_plugin_opener::init())
        .manage(AppState {
            engine: Arc::from(engine::current()), tasks: tasks::Tasks::default(),
            closing: AtomicBool::new(false), queries: tokio::sync::Semaphore::new(2),
        })
        .invoke_handler(tauri::generate_handler![diagnose, query_engine, start_operation,
            task_password, cancel_task, task_history, open_web])
        .on_window_event(|window, event| {
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                api.prevent_close();
                request_shutdown(window.app_handle());
            }
        })
        .build(tauri::generate_context!())
        .expect("No se pudo iniciar Nexum Desktop")
        .run(|app, event| {
            if let tauri::RunEvent::ExitRequested { code: None, api, .. } = event {
                api.prevent_exit();
                request_shutdown(app);
            }
        });
}
