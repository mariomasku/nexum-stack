use std::process::Stdio;
use tokio::{io::{AsyncRead, AsyncReadExt}, process::{Child, Command}, time::{timeout, Duration}};
use crate::model::{EngineError, Result};

pub struct Output { pub code: i32, pub text: String }

pub fn configure(command: &mut Command) {
    command.kill_on_drop(true);
    #[cfg(unix)]
    { command.process_group(0); }
    #[cfg(windows)]
    { command.creation_flags(0x08000004); } // CREATE_NO_WINDOW | CREATE_SUSPENDED
}

async fn bounded_read(mut reader: impl AsyncRead + Unpin) -> std::io::Result<Vec<u8>> {
    let mut bytes = Vec::new();
    (&mut reader).take(4 * 1024 * 1024 + 1).read_to_end(&mut bytes).await?;
    if bytes.len() > 4 * 1024 * 1024 {
        return Err(std::io::Error::other("Salida del motor demasiado grande."));
    }
    Ok(bytes)
}

pub async fn capture(mut command: Command, seconds: u64) -> Result<Output> {
    capture_command(&mut command, seconds, None).await
}

#[cfg(windows)]
pub async fn capture_with_input(mut command: Command, seconds: u64, input: &[u8]) -> Result<Output> {
    capture_command(&mut command, seconds, Some(input)).await
}

async fn capture_command(command: &mut Command, seconds: u64, input: Option<&[u8]>) -> Result<Output> {
    use tokio::io::AsyncWriteExt;
    configure(command);
    command.stdin(if input.is_some() { Stdio::piped() } else { Stdio::null() })
        .stdout(Stdio::piped()).stderr(Stdio::piped());
    let mut child = command.spawn()?;
    let _tree = TreeGuard::new(&child)?;
    let stdout = child.stdout.take().ok_or_else(|| EngineError::new("pipe", "Falta stdout."))?;
    let stderr = child.stderr.take().ok_or_else(|| EngineError::new("pipe", "Falta stderr."))?;
    let stdin = child.stdin.take();
    let operation = async {
        let write = async move {
            if let (Some(mut stdin), Some(input)) = (stdin, input) {
                stdin.write_all(input).await?;
                stdin.shutdown().await?;
            }
            Ok::<(), std::io::Error>(())
        };
        let (status, out, err, ()) = tokio::try_join!(child.wait(), bounded_read(stdout), bounded_read(stderr), write)?;
        let mut text = String::from_utf8_lossy(&out).into_owned();
        if !err.is_empty() { text.push('\n'); text.push_str(&String::from_utf8_lossy(&err)); }
        Ok::<Output, std::io::Error>(Output { code: status.code().unwrap_or(-1), text })
    };
    match timeout(Duration::from_secs(seconds), operation).await {
        Ok(Ok(output)) => Ok(output),
        Ok(Err(error)) => {
            drop(_tree);
            let _ = child.kill().await;
            Err(error.into())
        }
        Err(_) => {
            // Drop tree guard before waiting, so children holding pipes also exit.
            drop(_tree);
            let _ = child.kill().await;
            Err(EngineError::new("timeout", "El motor no respondió dentro del tiempo previsto."))
        }
    }
}

pub struct TreeGuard {
    #[cfg(unix)]
    pid: i32,
    #[cfg(windows)]
    handle: isize,
}

impl TreeGuard {
    pub fn new(child: &Child) -> Result<Self> {
        #[cfg(unix)]
        { Ok(Self { pid: child.id().ok_or_else(|| EngineError::new("process", "Proceso terminado."))? as i32 }) }
        #[cfg(windows)]
        {
            use windows_sys::Win32::{Foundation::CloseHandle, System::JobObjects::*};
            unsafe {
                let handle = CreateJobObjectW(std::ptr::null(), std::ptr::null());
                if handle.is_null() { return Err(std::io::Error::last_os_error().into()); }
                let mut limits: JOBOBJECT_EXTENDED_LIMIT_INFORMATION = std::mem::zeroed();
                limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
                let Some(process) = child.raw_handle() else {
                    CloseHandle(handle);
                    return Err(EngineError::new("process", "Proceso terminado."));
                };
                if SetInformationJobObject(handle, JobObjectExtendedLimitInformation,
                    &limits as *const _ as *const _, std::mem::size_of_val(&limits) as u32) == 0
                    || AssignProcessToJobObject(handle, process as _) == 0 {
                    let error = std::io::Error::last_os_error();
                    CloseHandle(handle);
                    return Err(error.into());
                }
                // Assign before any user code runs; otherwise a fast child can
                // spawn descendants outside the job between spawn and assignment.
                if let Err(error) = resume_child(child) {
                    CloseHandle(handle);
                    return Err(error);
                }
                Ok(Self { handle: handle as isize })
            }
        }
    }
}

#[cfg(windows)]
fn resume_child(child: &Child) -> Result<()> {
    use windows_sys::Win32::{
        Foundation::{CloseHandle, INVALID_HANDLE_VALUE},
        System::{Diagnostics::ToolHelp::*, Threading::{OpenThread, ResumeThread, THREAD_SUSPEND_RESUME}},
    };
    let pid = child.id().ok_or_else(|| EngineError::new("process", "Proceso terminado."))?;
    unsafe {
        let snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
        if snapshot == INVALID_HANDLE_VALUE { return Err(std::io::Error::last_os_error().into()); }
        let mut entry: THREADENTRY32 = std::mem::zeroed();
        entry.dwSize = std::mem::size_of::<THREADENTRY32>() as u32;
        let mut more = Thread32First(snapshot, &mut entry);
        let mut result = Err(EngineError::new("process", "No se encuentra el hilo inicial del proceso."));
        while more != 0 {
            if entry.th32OwnerProcessID == pid {
                let thread = OpenThread(THREAD_SUSPEND_RESUME, 0, entry.th32ThreadID);
                if thread.is_null() {
                    result = Err(std::io::Error::last_os_error().into());
                } else {
                    result = if ResumeThread(thread) == u32::MAX {
                        Err(std::io::Error::last_os_error().into())
                    } else { Ok(()) };
                    CloseHandle(thread);
                }
                break;
            }
            entry.dwSize = std::mem::size_of::<THREADENTRY32>() as u32;
            more = Thread32Next(snapshot, &mut entry);
        }
        CloseHandle(snapshot);
        result
    }
}

impl Drop for TreeGuard {
    fn drop(&mut self) {
        #[cfg(unix)]
        unsafe { libc::kill(-self.pid, libc::SIGKILL); }
        #[cfg(windows)]
        unsafe { windows_sys::Win32::Foundation::CloseHandle(self.handle as _); }
    }
}
