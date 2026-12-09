---
version: 1
slug: "ui-src-main-elm"
primary_target: "ui/src/Main.elm"
related_targets: ["dist/index.html","dist/glue.js"]
---

# Surface: Tiny Tuner main window (tuner + fretboard views)

Scope: the whole app surface (one small window, two views). Visitor mode: **Operate** — the user is tuning a guitar and glances at the screen mid-task.

Audience & job: classical/acoustic guitarist at a desk, laptop mic, wants the string in tune in seconds; secondary job: set historical reference pitch (A=392/415/430/432/440/442/466) and see where a pitch lives on the neck.

Constraints (user-pinned): lite/minimal; light AND dark mode; must not look AI-generated, Java-desktop, or web-page-like; keyboard shortcuts for reference pitch; small floating window (~340×480); native-macOS guest feel. Elm renders everything; no network at runtime.

## Direction contract

THESIS: The tuner is an engraved urtext page — measurement rendered in music engraving's own grammar. The cents meter IS a five-line staff and the detected pitch a notehead: sharp floats above the center line, flat sinks below, in tune sits exactly on it. Refuses the category default: a needle arc in green/red zones inside a generic gray utility window.

OWN-WORLD: Paper ground #FAF9F4 (light) / printing-plate #161511 (dark). One fixed five-step ink ramp per mode supplies every gray — no ad-hoc tones (raise: exposure record). One reserved signal color, Bärenreiter petrol #2E5F6D (light) / #6FABBC (dark), appears only when a string lands in tune and holds until noticed (raise: boarding pass). Type: macOS system Didot for the monumental note letter, headings, and italic indications (sharp/flat set like expression marks); system SF for micro-labels and tabular figures. Hairline rules (0.5px retina) everywhere lines appear; letterspaced caps for running heads; no shadows, no gradients, no rounded chips — print has none. Music symbols (noteheads, staff, accidentals) drawn as engraved SVG ovals and hairlines, never emoji or icon-font glyphs.

STORY: Launch → the page is already listening (faint "listening" indication, level as a quiet engraving mark). Play a string → the notehead appears on the staff and drifts with pitch; the note letter stands monumental. Pull it into tune → the notehead settles on the center line and the petrol signal holds. The footer colophon reads "A4 = 440 Hz · STANDARD"; arrow keys or clicks move through the seven printed presets, each with fixed furniture: value · era · one-line note (raise: mascot catalog). F turns the page to the fretboard plate.

FIRST VIEWPORT: 340×480. Top: hidden-titlebar drag strip; running head "TUNER — FRETBOARD" as printed text, active word in full ink. Upper third: monumental note letter (Didot ~110px) with accidental and octave, cents figure small beside it like a fingering number. Center: full-width five-line engraved staff, center line slightly heavier; the live notehead (rotated engraved oval) rides vertically, ±50¢ across the staff; small italic "sharp" above-right, "flat" below-right, set like cresc. marks. Footer: double hairline rule, colophon "A4 = 440 Hz · STANDARD" in letterspaced small caps, beneath it the seven preset figures in a printed row, current one in petrol with engraved bracket. Primary action = playing the guitar; the only pointer actions are the preset row, the running-head view toggle, and the theme toggle (a small sun/plate mark in the top corner).

Signature interaction: the notehead-on-staff cents meter, with the petrol in-tune hold. Motion grammar: ink appears/settles (fast fade+small settle, ~120ms); nothing slides or bounces; fixed registration — silence, listening, and in-tune change ink only, never geometry (raise: botanical folio). Fretboard plate: luthier-drawing neck (hairlines, measured fret numbers), detected pitch positions as a measured dot ramp — exact pitch large filled, octave echoes small open circles (raise: star atlas).

FORM: Urtext engraved edition page — candidate 3 of my ordered grounded list (after Braun panel, luthier plan). Seed key: 1164cd2f. Code-led by recorded round answer (no comp owed).

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance.

Unresolved: app icon design (engraved notehead on paper) — produced at bundle time.

## Amendments (post-review citations and user pins, 2026-12-08)

- User pins added mid-build, quoted, overriding anything above: "don't use italics" (all `font-style: italic` removed); "make the font size less skinny" (small Didot settings raised in size, weight 500–600); "don't say the philosophical pitch — sounds like AI, only state facts" (432 note now reads "endorsed by Verdi in 1884"; all preset notes factual).
- Cents figure placement: cited adaptation — cents reads in the metrics line under the letter ("+12¢ · 326.4 Hz"); the fingering slot beside the letter is occupied by the octave numeral.
- Mic selector: user-requested addition ("I need a way to select a mic"); weight-500 printed line at the colophon foot (native select, ink-3).
- Window height 480 → 500 to house the mic line; minimum 320×460.
- Staff expression words (sharp/flat/mf), inactive running-head word, and mic line: ink-3 floor for functional text; selected preset carries an engraved petrol bottom bracket, not a plain underline.
- Fretboard echoes cover every in-range octave of the detected pitch class (±12/24/36 MIDI) as open circles on the measured dot ramp; position count stays exact-only.
