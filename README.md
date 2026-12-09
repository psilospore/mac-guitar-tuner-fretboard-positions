# Tiny Tuner

This project is AI Generated, and the following text is AI Generated.

A tiny macOS guitar tuner, styled like an engraved urtext edition: the cents
meter is a five-line staff, and the detected pitch rides it as a notehead —
sharp floats above the center line, flat sinks below, in tune settles on it
in petrol ink.

- **Chromatic tuner** — note, octave, cents, frequency; mic level shown as a
  dynamic marking (*p* … *f*).
- **Fretboard mode** — a luthier-style classical neck showing every position
  of the detected pitch (filled notehead = exact pitch, open circles = the
  same pitch class in other octaves).
- **Historical reference pitches** — A4 = 392 (French Baroque), 415 (Baroque),
  430 (Classical), 432 (Verdi), 440 (default), 442 (orchestral), 466 (Chorton).
- **Light & dark** (paper / printing plate), follows the system by default.
- **Microphone selector** at the foot of the page.

## Install

Download the `.dmg` from [Releases](../../releases), open it, and drag
**Tiny Tuner** into Applications.

> **First launch:** the app is not notarized by Apple (no $99 developer
> certificate), so macOS will warn you. **Right-click the app → Open → Open**
> — once. After that it opens normally. Apple Silicon only for now.
> It will ask for microphone access; that's the whole point of a tuner.

## Keyboard

| Key | Action |
|---|---|
| `1`–`7` | Select reference pitch preset |
| `←` / `→` | Cycle reference pitch |
| `F` | Toggle tuner / fretboard |
| `D` | Toggle light / dark |

## Architecture

- `ui/` — **Elm** (all UI, note math, SVG staff & fretboard) → compiled to `dist/elm.js`
- `src-tauri/` — **Rust**: cpal microphone capture + YIN pitch detection
  (pure functions, ~15 analysis frames/s) emitting `pitch` events to the webview
- `dist/` — static shell (`index.html`, `style.css`, `glue.js` bridging Tauri
  events to Elm ports; includes a demo oscillator when opened in a plain browser)
- Tauri v2 shell; the bundle is ~8 MB.

## Build

```sh
npm install          # Tauri CLI
npm run dev          # develop (compiles Elm, runs the app)
npm run build        # release bundle → src-tauri/target/release/bundle/macos/Tiny Tuner.app
cd src-tauri && cargo test   # YIN detector unit tests
```

Requires: Rust (≥1.92), Elm 0.19.1, Node. Microphone permission is requested
on first launch (`NSMicrophoneUsageDescription` in `src-tauri/Info.plist`).

## License

MIT — see [LICENSE](LICENSE).
