use std::sync::{Arc, Mutex};
use crate::model::{EngineError, Result};

tokio::task_local! { pub static CURRENT: Control; }

#[derive(Default)]
struct State {
    cancelled: bool,
    critical: bool,
    last_progress: Option<(String, Option<u8>)>,
}

#[derive(Clone)]
pub struct Control {
    state: Arc<Mutex<State>>,
    notify: Arc<dyn Fn(&str, String, Option<f64>) + Send + Sync>,
    signal: Arc<tokio::sync::Notify>,
}

impl Control {
    pub fn new(notify: impl Fn(&str, String, Option<f64>) + Send + Sync + 'static) -> Self {
        Self { state: Arc::new(Mutex::new(State::default())), notify: Arc::new(notify),
            signal: Arc::new(tokio::sync::Notify::new()) }
    }

    pub fn cancel(&self) -> Result<()> {
        let mut state = self.state.lock().unwrap_or_else(|error| error.into_inner());
        if state.critical {
            return Err(EngineError::new("criticalPhase", "La tarea está aplicando cambios o restaurando datos. Espera a que termine."));
        }
        state.cancelled = true;
        (self.notify)("cancelling", "Cancelando preparación y recogiendo recursos propios.".into(), None);
        self.signal.notify_one();
        Ok(())
    }

    pub fn check(&self) -> Result<()> {
        if self.state.lock().unwrap_or_else(|error| error.into_inner()).cancelled {
            return Err(EngineError::new("cancelled", "Tarea cancelada antes de aplicar cambios."));
        }
        Ok(())
    }

    async fn cancelled(&self) {
        loop {
            let signal = self.signal.notified();
            if self.check().is_err() { return; }
            signal.await;
        }
    }

    pub fn critical(&self, message: &str) -> Result<()> {
        let mut state = self.state.lock().unwrap_or_else(|error| error.into_inner());
        if state.cancelled { return Err(EngineError::new("cancelled", "Tarea cancelada antes de aplicar cambios.")); }
        state.critical = true;
        drop(state);
        (self.notify)("critical", message.into(), None);
        Ok(())
    }

    pub fn progress(&self, message: &str, percent: Option<u8>) {
        let mut state = self.state.lock().unwrap_or_else(|error| error.into_inner());
        let next = (message.to_owned(), percent);
        if state.last_progress.as_ref() == Some(&next) { return; }
        state.last_progress = Some(next);
        drop(state);
        (self.notify)("progress", message.into(), percent.map(f64::from));
    }
}

pub fn current() -> Option<Control> { CURRENT.try_with(Clone::clone).ok() }
pub fn checkpoint() -> Result<()> { current().map_or(Ok(()), |control| control.check()) }
pub fn critical(message: &str) -> Result<()> { current().map_or(Ok(()), |control| control.critical(message)) }
pub fn progress(message: &str, percent: Option<u8>) {
    if let Some(control) = current() { control.progress(message, percent); }
}

pub async fn cancellable<T>(work: impl std::future::Future<Output = Result<T>>) -> Result<T> {
    if let Some(control) = current() {
        control.check()?;
        tokio::select! {
            result = work => result,
            _ = control.cancelled() => Err(EngineError::new("cancelled", "Descarga cancelada.")),
        }
    } else { work.await }
}
