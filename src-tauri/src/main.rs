#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod audio;

use std::sync::{mpsc, Mutex};

struct EngineCtl(Mutex<mpsc::Sender<audio::Ctl>>);

#[tauri::command]
fn set_input_device(name: String, ctl: tauri::State<EngineCtl>) {
    if let Ok(tx) = ctl.0.lock() {
        let _ = tx.send(audio::Ctl::SetDevice(name));
    }
}

fn main() {
    let (tx, rx) = mpsc::channel();
    tauri::Builder::default()
        .manage(EngineCtl(Mutex::new(tx)))
        .invoke_handler(tauri::generate_handler![set_input_device])
        .setup(move |app| {
            let handle = app.handle().clone();
            std::thread::spawn(move || audio::run(handle, rx));
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
