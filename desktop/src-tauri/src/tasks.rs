use std::{collections::VecDeque, process::Stdio, sync::{Arc, Mutex}};
use tauri::{AppHandle, Emitter};
use tokio::{io::{AsyncBufReadExt, AsyncReadExt, AsyncWriteExt, BufReader}, process::Command, sync::mpsc};
use crate::{model::*, process};

struct Active {
    id: String,
    input: mpsc::Sender<String>,
    state: String,
}

#[derive(Default)]
struct Inner {
    active: Option<Active>,
    history: VecDeque<TaskEvent>,
    #[cfg(windows)]
    native: Option<crate::native_task::Control>,
}

#[derive(Clone, Default)]
pub struct Tasks(Arc<Mutex<Inner>>);

impl Tasks {
    pub fn running(&self) -> bool {
        self.0.lock().unwrap_or_else(|e| e.into_inner()).active.is_some()
    }

    pub fn history(&self) -> Vec<TaskEvent> {
        self.0.lock().unwrap_or_else(|e| e.into_inner()).history.iter().cloned().collect()
    }

    fn emit(&self, app: &AppHandle, event: TaskEvent) {
        let mut inner = self.0.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(active) = &mut inner.active {
            if active.id == event.id && event.state != "output" && event.state != "progress" {
                active.state = event.state.clone();
            }
        }
        // Bounded in-memory history; no task secrets are persisted to disk.
        inner.history.push_back(event.clone());
        while inner.history.len() > 200 { inner.history.pop_front(); }
        drop(inner);
        let _ = app.emit("nexum:task", &event);
    }

    pub async fn input(&self, id: &str, password: Option<String>) -> Result<()> {
        let sender = {
            let inner = self.0.lock().unwrap_or_else(|e| e.into_inner());
            let active = inner.active.as_ref().filter(|t| t.id == id)
                .ok_or_else(|| EngineError::new("taskMissing", "La tarea ya no está activa."))?;
            if password.is_some() && active.state != "password" {
                return Err(EngineError::new("passwordNotRequested", "La tarea no solicita contraseña."));
            }
            active.input.clone()
        };
        let message = if let Some(value) = password {
            if value.len() > 4096 || value.chars().any(|c| matches!(c, '\n' | '\r' | '\0')) {
                return Err(EngineError::new("invalidPassword", "Contraseña no válida."));
            }
            serde_json::json!({"type": "password", "value": value})
        } else { serde_json::json!({"type": "cancel"}) };
        sender.send(format!("{message}\n")).await
            .map_err(|_| EngineError::new("taskClosed", "El canal de la tarea está cerrado."))
    }

    pub fn start(&self, app: AppHandle, mut command: Command) -> Result<String> {
        let id = uuid::Uuid::new_v4().to_string();
        let (sender, mut receiver) = mpsc::channel::<String>(4);
        {
            let mut inner = self.0.lock().unwrap_or_else(|e| e.into_inner());
            if inner.active.is_some() {
                return Err(EngineError::new("taskBusy", "Ya hay una tarea modificando el entorno."));
            }
            inner.active = Some(Active { id: id.clone(), input: sender, state: "starting".into() });
        }
        process::configure(&mut command);
        command.stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped());
        let tasks = self.clone();
        let task_id = id.clone();
        tauri::async_runtime::spawn(async move {
            let emit = |state: &str, message: String| tasks.emit(&app, TaskEvent {
                id: task_id.clone(), state: state.into(), message, progress: None, exit_code: None,
            });
            let result: Result<()> = async {
                let mut child = command.spawn()?;
                let _tree = process::TreeGuard::new(&child)?;
                let mut input = child.stdin.take().ok_or_else(|| EngineError::new("pipe", "Falta stdin."))?;
                let stdout = child.stdout.take().ok_or_else(|| EngineError::new("pipe", "Falta stdout."))?;
                let stderr = child.stderr.take().ok_or_else(|| EngineError::new("pipe", "Falta stderr."))?;
                // Drain stderr, but never forward raw transport errors or possible secrets.
                let drain = async move {
                    let mut stream = stderr;
                    let mut buffer = [0; 4096];
                    while stream.read(&mut buffer).await.unwrap_or(0) > 0 {}
                };
                let mut lines = BufReader::new(stdout).lines();
                let mut terminal = false;
                let closing_transport = async {
                    let transport = async {
                        loop {
                            tokio::select! {
                                line = lines.next_line() => {
                                    let Some(line) = line? else { break; };
                                    if line.len() > 131072 {
                                        return Err(EngineError::new("transport", "Evento de tarea demasiado grande."));
                                    }
                                    let mut event: TaskEvent = serde_json::from_str(&line)
                                        .map_err(|_| EngineError::new("transport", "Respuesta del puente de tareas no válida."))?;
                                    event.id = task_id.clone();
                                    terminal |= matches!(event.state.as_str(), "succeeded" | "failed" | "cancelled");
                                    tasks.emit(&app, event);
                                }
                                message = receiver.recv() => {
                                    match message {
                                        Some(message) => input.write_all(message.as_bytes()).await?,
                                        None => { input.shutdown().await?; break; }
                                    }
                                }
                            }
                        }
                        Ok::<(), EngineError>(())
                    };
                    let result = transport.await;
                    // Closing stdin lets bridge cancel/reap even on protocol errors.
                    let _ = input.shutdown().await;
                    drop(input);
                    result
                };
                let (result, _) = tokio::join!(closing_transport, drain);
                let status = child.wait().await?;
                result?;
                if !terminal {
                    emit("failed", format!("El puente terminó sin resultado ({}).", status.code().unwrap_or(-1)));
                }
                Ok(())
            }.await;
            if let Err(error) = result { emit("failed", error.message); }
            tasks.0.lock().unwrap_or_else(|e| e.into_inner()).active = None;
        });
        Ok(id)
    }

    #[cfg(windows)]
    pub fn cancel_native(&self, id: &str) -> Result<()> {
        let control = {
            let inner = self.0.lock().unwrap_or_else(|error| error.into_inner());
            if !inner.active.as_ref().is_some_and(|active| active.id == id) {
                return Err(EngineError::new("taskMissing", "La tarea ya no está activa."));
            }
            inner.native.clone().ok_or_else(|| EngineError::new("taskClosed", "La tarea ya terminó."))?
        };
        control.cancel()
    }

    #[cfg(windows)]
    pub fn start_native<F>(&self, app: AppHandle, work: F) -> Result<String>
    where F: std::future::Future<Output = Result<String>> + Send + 'static {
        let id = uuid::Uuid::new_v4().to_string();
        let (sender, _receiver) = mpsc::channel(1);
        let (event_tasks, event_app, event_id) = (self.clone(), app.clone(), id.clone());
        let control = crate::native_task::Control::new(move |state, message, progress| {
            event_tasks.emit(&event_app, TaskEvent { id: event_id.clone(), state: state.into(),
                message, progress, exit_code: None });
        });
        {
            let mut inner = self.0.lock().unwrap_or_else(|e| e.into_inner());
            if inner.active.is_some() {
                return Err(EngineError::new("taskBusy", "Ya hay una tarea modificando el entorno."));
            }
            inner.active = Some(Active { id: id.clone(), input: sender, state: "native".into() });
            inner.native = Some(control.clone());
        }
        let tasks = self.clone();
        let task_id = id.clone();
        tauri::async_runtime::spawn(async move {
            tasks.emit(&app, TaskEvent { id: task_id.clone(), state: "running".into(),
                message: "Ejecutando operación nativa.".into(), progress: None, exit_code: None });
            let result = tokio::spawn(crate::native_task::CURRENT.scope(control, work)).await
                .unwrap_or_else(|_| Err(EngineError::new("nativeTask", "La tarea nativa terminó de forma inesperada. Revisa sus registros de recuperación.")));
            let (state, message, code) = match result {
                Ok(text) => ("succeeded", text, 0),
                Err(error) if error.code == "cancelled" => ("cancelled", error.message, 0),
                Err(error) => ("failed", error.message, 1),
            };
            tasks.emit(&app, TaskEvent { id: task_id, state: state.into(), message,
                progress: None, exit_code: Some(code) });
            let mut inner = tasks.0.lock().unwrap_or_else(|e| e.into_inner());
            inner.active = None;
            inner.native = None;
        });
        Ok(id)
    }
}
