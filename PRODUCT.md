# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

(Tauri-wrapped desktop app on macOS; the UI layer is web-rendered in a native WKWebView. Design language targets a clean native-macOS feel, not a website.)

## Stack

Confirmed with user: **Elm frontend + Rust audio engine** in a Tauri v2 shell. (User first floated Haskell backend + Elm, then opted for Rust for efficiency, asking for a restrained Haskell-flavored style: pure functions for DSP, iterator pipelines, no over-abstraction.)

- `ui/` — Elm 0.19.1: all UI, note math (note name, cents, octave relative to selected reference pitch), fretboard rendering (SVG).
- `src-tauri/` — Rust/Tauri v2: cpal mic capture (direct CoreAudio), YIN pitch detection as pure functions, emits `pitch` events (`{freq, clarity, level}`) to the webview at ~15 Hz. UI logic never lives here.

## Users

Guitarist (the user themself) tuning a guitar at a desk with the laptop's microphone. Primarily classical/acoustic guitar. Secondary use: exploring historical temperament reference pitches (Baroque/Renaissance ensembles, recordings at A≠440).

## Product Purpose

A tiny, instant-on chromatic tuner: open it, play a string, see the note and how many cents sharp/flat. Success = tuning a guitar accurately in under a minute with zero configuration, and the app feeling like a native macOS utility.

## Positioning

Unlike phone tuner apps (ad-cluttered) and web tuners (browser chrome, tab hunting), this is a small always-available desktop utility with first-class historical reference pitches and a fretboard-location view that shows *where* a detected pitch lives on a classical guitar neck.

## Operating Context

- Small floating window (~340×460 confirmed), hidden-titlebar macOS look; fretboard mode may expand width.
- Input: built-in laptop mic (noisy environment tolerance matters; show signal level / "listening" state).
- Standard guitar tuning E2 A2 D3 G3 B3 E4, scaled by the selected reference pitch.

## Capabilities and Constraints

- Chromatic auto-detection (no string pre-selection), note + cents deviation display.
- Reference pitch presets, keyboard-switchable: 392 (French Baroque), 415 (Baroque — user confirmed 412 was a typo), 430 (Classical), 432, 440 (default), 442 (modern orchestral), 466 (Renaissance/chorton).
- Fretboard mode: classical guitar visualization highlighting every string/fret position producing the detected pitch (exact pitch strongly, same pitch class in other octaves faintly).
- Light and dark mode; follows system by default, manual toggle.
- Detection range must cover at least E2 (~82 Hz) down through drop-D (~73 Hz) up past E4 harmonics.
- No network access, no accounts, no persistence requirements beyond remembering last reference pitch/theme (nice-to-have via localStorage).
- Keyboard shortcuts are a stated requirement for reference-pitch switching.

## Brand Commitments

Name: "Tiny Tuner" (working name, not user-pinned). User-pinned aesthetic constraints: lite/minimal, light + dark modes, must NOT look AI-generated, Java-desktop, or web-page-like; clean minimal native feel.

## Evidence on Hand

None (greenfield). No testimonials, logos, or external assets exist; do not fabricate any.

## Product Principles

1. Instant utility: pitch readout visible and live within a second of launch; everything else is secondary.
2. The needle never lies: smooth the display, never fake stability — a tuner that flatters is useless.
3. Tiny means tiny: one window, two views (tuner / fretboard), no settings screens.
4. Historical pitch is a first-class feature, not a buried option.
5. Native guest: respects macOS conventions (system font, vibrancy-adjacent neutrality, dark mode) rather than importing web aesthetics.
