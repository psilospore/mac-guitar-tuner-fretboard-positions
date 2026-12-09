//! Microphone capture and pitch detection.
//!
//! The DSP core is pure functions over sample slices (YIN normalized
//! difference); the only stateful part is the capture loop that feeds
//! them, emits frames to the webview, and swaps input devices on request.

use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use serde::Serialize;
use std::collections::VecDeque;
use std::sync::mpsc;
use std::time::Duration;
use tauri::Emitter;

/// One analysis result sent to the UI. `freq` is None when no confident
/// pitch is present (silence, noise, or level below the gate).
#[derive(Clone, Copy, Serialize)]
pub struct Frame {
    pub freq: Option<f32>,
    pub clarity: f32,
    pub level: f32,
}

/// Control messages from the UI thread.
pub enum Ctl {
    SetDevice(String),
}

const MIN_FREQ: f32 = 55.0; // A1: covers drop tunings below guitar E2
const MAX_FREQ: f32 = 1400.0; // above guitar fret 19 on high E
const WINDOW: usize = 2048; // correlation terms per lag
const FRAMES_PER_SEC: f32 = 15.0;
const YIN_THRESHOLD: f32 = 0.15;
const LEVEL_GATE: f32 = 0.0045;

pub fn rms(xs: &[f32]) -> f32 {
    if xs.is_empty() {
        return 0.0;
    }
    (xs.iter().map(|x| x * x).sum::<f32>() / xs.len() as f32).sqrt()
}

/// YIN cumulative mean normalized difference d'(tau) for tau in 1..=max_tau.
/// Index i holds d'(i + 1).
fn normalized_difference(xs: &[f32], max_tau: usize) -> Vec<f32> {
    let diff: Vec<f32> = (1..=max_tau)
        .map(|tau| {
            xs[..WINDOW]
                .iter()
                .zip(&xs[tau..tau + WINDOW])
                .map(|(a, b)| (a - b) * (a - b))
                .sum()
        })
        .collect();
    let mut running = 0.0;
    diff.iter()
        .enumerate()
        .map(|(i, &d)| {
            running += d;
            if running > 0.0 {
                d * (i + 1) as f32 / running
            } else {
                1.0
            }
        })
        .collect()
}

/// Refine a lag estimate by fitting a parabola through its neighbors.
fn parabolic_min(nd: &[f32], i: usize) -> f32 {
    let tau = (i + 1) as f32;
    if i == 0 || i + 1 >= nd.len() {
        return tau;
    }
    let (a, b, c) = (nd[i - 1], nd[i], nd[i + 1]);
    let denom = a - 2.0 * b + c;
    if denom.abs() < f32::EPSILON {
        tau
    } else {
        tau + 0.5 * (a - c) / denom
    }
}

/// The first dip under the YIN threshold wins; walk it downhill to its
/// local minimum so the parabolic fit sits on the true dip.
fn pick_dip(nd: &[f32], min_tau: usize) -> Option<usize> {
    let start = min_tau.saturating_sub(1).max(1);
    let mut i = (start..nd.len() - 1).find(|&i| nd[i] < YIN_THRESHOLD)?;
    while i + 1 < nd.len() && nd[i + 1] < nd[i] {
        i += 1;
    }
    Some(i)
}

/// Detect pitch over the most recent samples. Returns (freq_hz, clarity).
pub fn detect_pitch(xs: &[f32], rate: f32) -> Option<(f32, f32)> {
    let max_tau = (rate / MIN_FREQ) as usize;
    let min_tau = (rate / MAX_FREQ) as usize;
    if xs.len() < WINDOW + max_tau {
        return None;
    }
    let nd = normalized_difference(xs, max_tau);
    let i = pick_dip(&nd, min_tau)?;
    let tau = parabolic_min(&nd, i);
    let freq = rate / tau;
    if !(MIN_FREQ..=MAX_FREQ).contains(&freq) {
        return None;
    }
    Some((freq, (1.0 - nd[i]).clamp(0.0, 1.0)))
}

pub fn analyze(xs: &[f32], rate: f32) -> Frame {
    let level = rms(&xs[xs.len().saturating_sub(WINDOW)..]);
    let pitch = if level >= LEVEL_GATE {
        detect_pitch(xs, rate)
    } else {
        None
    };
    Frame {
        freq: pitch.map(|p| p.0),
        clarity: pitch.map_or(0.0, |p| p.1),
        level,
    }
}

/// Deinterleave: keep channel 0 only.
fn mono(interleaved: &[f32], channels: usize) -> Vec<f32> {
    interleaved.iter().step_by(channels.max(1)).copied().collect()
}

fn input_device_names(host: &cpal::Host) -> Vec<String> {
    host.input_devices()
        .map(|devices| devices.filter_map(|d| d.name().ok()).collect())
        .unwrap_or_default()
}

fn pick_device(host: &cpal::Host, wanted: &Option<String>) -> Option<cpal::Device> {
    let by_name = wanted.as_ref().and_then(|name| {
        host.input_devices()
            .ok()
            .and_then(|mut ds| ds.find(|d| d.name().map(|n| &n == name).unwrap_or(false)))
    });
    by_name.or_else(|| host.default_input_device())
}

/// Engine thread. Owns the cpal stream for the lifetime of the app,
/// emits a `pitch` Frame to the webview ~15 times a second, announces
/// available `devices`, and rebuilds the stream when the UI picks a
/// different microphone. Emits `engine-error` if capture can't start.
pub fn run(app: tauri::AppHandle, ctl: mpsc::Receiver<Ctl>) {
    let mut wanted: Option<String> = None;
    loop {
        match capture(&app, &ctl, &mut wanted) {
            Ok(true) => continue, // device switch requested; rebuild
            Ok(false) => return,  // app shutting down
            Err(msg) => {
                eprintln!("engine error: {msg}");
                let _ = app.emit("engine-error", msg);
                // wait until the UI picks another device before retrying
                match ctl.recv() {
                    Ok(Ctl::SetDevice(name)) => wanted = Some(name),
                    Err(_) => return,
                }
            }
        }
    }
}

/// Returns Ok(true) to rebuild with a new device, Ok(false) on shutdown.
fn capture(
    app: &tauri::AppHandle,
    ctl: &mpsc::Receiver<Ctl>,
    wanted: &mut Option<String>,
) -> Result<bool, String> {
    let host = cpal::default_host();
    let device = pick_device(&host, wanted).ok_or("No microphone found")?;
    let current = device.name().unwrap_or_default();
    let _ = app.emit(
        "devices",
        serde_json::json!({ "all": input_device_names(&host), "current": current }),
    );
    #[cfg(debug_assertions)]
    eprintln!("input device: {current}");

    let config = device
        .default_input_config()
        .map_err(|e| format!("Microphone unavailable: {e}"))?;
    let rate = config.sample_rate().0 as f32;
    let channels = config.channels() as usize;

    let (tx, rx) = mpsc::channel::<Vec<f32>>();
    let stream = match config.sample_format() {
        cpal::SampleFormat::F32 => device.build_input_stream(
            &config.into(),
            move |data: &[f32], _| drop(tx.send(mono(data, channels))),
            |e| eprintln!("stream error: {e}"),
            None,
        ),
        cpal::SampleFormat::I16 => device.build_input_stream(
            &config.into(),
            move |data: &[i16], _| {
                let floats: Vec<f32> =
                    data.iter().map(|&s| s as f32 / i16::MAX as f32).collect();
                drop(tx.send(mono(&floats, channels)))
            },
            |e| eprintln!("stream error: {e}"),
            None,
        ),
        other => return Err(format!("Unsupported sample format {other:?}")),
    }
    .map_err(|e| format!("Could not open microphone: {e}"))?;
    stream.play().map_err(|e| format!("Could not start capture: {e}"))?;

    let needed = WINDOW + (rate / MIN_FREQ) as usize;
    let hop = (rate / FRAMES_PER_SEC) as usize;
    let mut buf: VecDeque<f32> = VecDeque::with_capacity(needed * 2);
    let mut since_emit = 0usize;
    #[cfg(debug_assertions)]
    let mut frame_count = 0u64;
    #[cfg(debug_assertions)]
    eprintln!("capture started: {rate} Hz, {channels} ch");

    loop {
        match ctl.try_recv() {
            Ok(Ctl::SetDevice(name)) => {
                if Some(&name) != wanted.as_ref() && name != current {
                    *wanted = Some(name);
                    return Ok(true);
                }
            }
            Err(mpsc::TryRecvError::Disconnected) => return Ok(false),
            Err(mpsc::TryRecvError::Empty) => {}
        }
        match rx.recv_timeout(Duration::from_millis(200)) {
            Ok(chunk) => {
                since_emit += chunk.len();
                buf.extend(chunk);
                while buf.len() > needed {
                    buf.pop_front();
                }
                if since_emit >= hop && buf.len() >= needed {
                    since_emit = 0;
                    let xs: Vec<f32> = buf.iter().copied().collect();
                    let frame = analyze(&xs, rate);
                    #[cfg(debug_assertions)]
                    {
                        frame_count += 1;
                        if let Some(f) = frame.freq {
                            eprintln!(
                                "pitch {f:.1} Hz  clarity {:.2}  level {:.4}",
                                frame.clarity, frame.level
                            );
                        } else if frame_count % 45 == 0 {
                            eprintln!("quiet  level {:.5}", frame.level);
                        }
                    }
                    let _ = app.emit("pitch", frame);
                }
            }
            Err(mpsc::RecvTimeoutError::Timeout) => {}
            Err(mpsc::RecvTimeoutError::Disconnected) => {
                return Err("Capture stream ended unexpectedly".into())
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sine(freq: f32, rate: f32, n: usize, amp: f32) -> Vec<f32> {
        (0..n)
            .map(|i| amp * (2.0 * std::f32::consts::PI * freq * i as f32 / rate).sin())
            .collect()
    }

    #[test]
    fn detects_guitar_open_strings() {
        let rate = 48000.0;
        let n = WINDOW + (rate / MIN_FREQ) as usize + 1;
        for target in [82.41f32, 110.0, 146.83, 196.0, 246.94, 329.63] {
            let xs = sine(target, rate, n, 0.3);
            let (freq, clarity) = detect_pitch(&xs, rate).expect("pitch detected");
            assert!(
                (freq - target).abs() / target < 0.005,
                "expected ~{target}, got {freq}"
            );
            assert!(clarity > 0.8, "low clarity {clarity} at {target}");
        }
    }

    #[test]
    fn silence_detects_nothing() {
        let rate = 48000.0;
        let n = WINDOW + (rate / MIN_FREQ) as usize + 1;
        assert!(detect_pitch(&vec![0.0; n], rate).is_none());
        assert_eq!(analyze(&vec![0.0; n], rate).freq, None);
    }
}
