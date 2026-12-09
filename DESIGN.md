---
name: Tiny Tuner
description: A chromatic tuner engraved like an urtext page — the cents meter is a five-line staff.
colors:
  paper: "#faf9f4"
  ink-1: "#161511"
  ink-2: "#45423b"
  ink-3: "#6e6a60"
  ink-4: "#aca79b"
  ink-5: "#e4e0d5"
  signal-petrol: "#2e5f6d"
  plate: "#161511"
  plate-ink-1: "#efece2"
  plate-ink-2: "#c4bfb2"
  plate-ink-3: "#8e897d"
  plate-ink-4: "#504c43"
  plate-ink-5: "#2a2720"
  plate-signal: "#6fabbc"
typography:
  display:
    fontFamily: "Didot, Bodoni 72, Hoefler Text, Georgia, serif"
    fontSize: "104px"
    fontWeight: 400
    lineHeight: 0.82
  headline:
    fontFamily: "Didot, Bodoni 72, Hoefler Text, Georgia, serif"
    fontSize: "34px"
    lineHeight: 1
  title:
    fontFamily: "Didot, Bodoni 72, Hoefler Text, Georgia, serif"
    fontSize: "13.5px"
    fontWeight: 600
    letterSpacing: "0.16em"
  body:
    fontFamily: "-apple-system, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 500
    lineHeight: 1.45
  label:
    fontFamily: "-apple-system, system-ui, sans-serif"
    fontSize: "11.5px"
    fontWeight: 500
    letterSpacing: "0.16em"
components:
  head-word:
    textColor: "{colors.ink-3}"
    typography: "{typography.label}"
    padding: "2px 2px"
  head-word-active:
    textColor: "{colors.ink-1}"
  preset-figure:
    textColor: "{colors.ink-3}"
    padding: "1px 1px 4px"
  preset-figure-selected:
    textColor: "{colors.signal-petrol}"
  mic-select:
    textColor: "{colors.ink-3}"
    backgroundColor: "transparent"
    width: "240px"
---

# Design System: Tiny Tuner

## Overview

**Creative North Star: "The Engraved Urtext Page"**

Tiny Tuner renders live pitch measurement in music engraving's own grammar. The window is a printed page, not an instrument panel: the cents meter IS a five-line staff and the detected pitch a notehead — sharp floats above the center line, flat sinks below, in tune sits exactly on it. Everything on screen is ink on paper: hairline rules, letterspaced running heads, a colophon footer, a luthier's measured plate for the fretboard view. The world explicitly refuses the category default (needle arc in green/red zones inside a gray utility chrome) and any web-page or Java-desktop feel.

The material is quantized ink. Each mode owns exactly one five-step ink ramp over its ground — warm paper (`#faf9f4`) in light, printing plate (`#161511`) in dark — and every gray on screen comes from that ramp; there are no ad-hoc tones. One reserved signal color, Bärenreiter petrol, appears only when a string lands in tune (and holds for the life of the note), plus the selected reference-pitch figure. There are no shadows, no gradients, no rounded chips, and — by user pin — no italics anywhere; print of this kind has none.

**Key Characteristics:**
- Measurement expressed as engraving: staff-as-meter, notehead-as-needle, dynamics marks (`p`–`f`) as the mic level indicator.
- One ground + one five-step ink ramp per mode; one reserved petrol signal.
- Didot for everything "printed" (note letter, headings, colophon, presets); system SF for micro-labels and tabular figures.
- Hairlines (0.5px CSS rules, 0.75px SVG strokes) wherever a line appears.
- Fixed registration: silence, listening, and in-tune change ink only, never geometry.
- All music symbols are authored inline SVG — never emoji, icon fonts, or system glyphs.

## Colors

A monochrome ink-on-paper system with a single reserved signal; color is an event, not a decoration.

### Primary
- **Bärenreiter Petrol** (`#2e5f6d` light / `#6fabbc` dark): the one signal. It appears only when the detected note is in tune — note letter, accidental, notehead, cents label, exact fretboard dots — and holds until the note dies. Its only other uses: the selected preset figure with its engraved bracket, `::selection`, and the focus-visible outline.

### Neutral
Each mode has a ground and a fixed five-step ink ramp (light → dark values; dark mode mirrors the roles):
- **Paper / Plate** (`#faf9f4` / `#161511`): the only background. No panels, cards, or secondary surfaces exist.
- **Ink 1 — Full Ink** (`#161511` / `#efece2`): monumental note letter, accidentals, nut line, center staff line, active running-head word, colophon line, exact-position dots.
- **Ink 2 — Reading Ink** (`#45423b` / `#c4bfb2`): cents value, string lines and string labels, hover states of functional text.
- **Ink 3 — Functional Ink** (`#6e6a60` / `#8e897d`): the floor for functional text — staff expression words, octave numeral, inactive running-head word, roman fret numerals, mic line, "listening", echo-dot strokes, hairline rules of the colophon.
- **Ink 4 — Faint Ink** (`#aca79b` / `#504c43`): fret lines, whole-rest glyph, the short head-rule between running-head words.
- **Ink 5 — Ghost Ink** (`#e4e0d5` / `#2a2720`): the quietest step; reserved for near-ground marks.

### Named Rules
**The One Signal Rule.** Petrol is earned, never ambient. It appears solely for the in-tune state (and its hold) and the selected preset. Nothing else — no hover, no branding, no second accent — may use it.

**The Quantized Ink Rule.** Every gray comes from the mode's five-step ramp. No ad-hoc tones, no opacity-mixed grays, no third palette.

## Typography

**Display Font:** Didot (with Bodoni 72, Hoefler Text, Georgia, serif)
**Body Font:** -apple-system / system-ui (SF)
**Label Font:** system SF, letterspaced uppercase

**Character:** High-contrast engraved serif for everything that reads as printed matter — the monumental note letter, colophon, preset figures, staff words — against quiet system sans for operational micro-text and tabular figures. No italics anywhere (user pin); small Didot settings are kept legible by raised size and weight (500–600), never by slanting.

### Hierarchy
- **Display** (400, 104px, 0.82): the note letter, the page's single monument. Octave numeral sits beside it in 16px tabular SF.
- **Headline** (400, 34px, 1.0): fretboard caption note (letter + octave).
- **Title** (600, 13.5px, 0.16em letterspacing, uppercase): the colophon line ("A4 = 440 Hz · STANDARD"). Preset figures are the same voice at 14.5px/600 with tabular numerals.
- **Body** (400–500, 13px, 1.45): base system text; metrics line uses `font-variant-numeric: tabular-nums` at weight 500.
- **Label** (500, 11.5px, 0.16em, uppercase): running-head words ("TUNER — FRETBOARD").
- **Printed small** (Didot 11–15px): staff expression words (14px), dynamics marks (16px), string labels (13px), roman numerals (11px, 0.08em), colophon note and mic line (12.5–13px, weight 500).

### Named Rules
**The No Italics Rule.** No `font-style: italic` anywhere, including expression words and the colophon note. User-pinned; legibility at small Didot sizes comes from weight 500–600 and raised sizes instead.

**The Tabular Figures Rule.** Every number that can change (cents, Hz, octave, presets) is set `tabular-nums` so readings never jitter horizontally.

## Layout

One column, 480px max width, centered; the page fills the viewport (`100vh`, overflow hidden) inside a small floating window (~340×500, minimum 320×460). Vertical structure is flex with fixed-height furniture: 40px hidden-titlebar drag strip (traffic lights at left, theme toggle at right), running head, a flexible body centered on the current view, then the colophon pinned at the foot. The note block is a fixed 148px box bottom-aligned so the letter, the whole rest, and the metrics line all register identically — states swap ink, not layout. SVG plates (staff `320×130`, neck `320×176`) run full width with capped heights (140px/176px). Spacing rhythm is tight and page-like: 2–15px steps, no large gutters.

## Elevation & Depth

Flat, absolutely. No shadows, no gradients, no layered surfaces anywhere in the shipped CSS. Depth is conveyed the way print conveys it: ink weight (nut 3px vs fret 0.75px; center staff line 1.4px vs staff lines 0.75px; graded string weights 0.7–1.8px) and the five-step ramp's recession from full ink to ghost ink.

### Named Rules
**The Printed Flat Rule.** If a treatment would not survive on a printed page — shadow, glow, gradient, blur — it does not exist here.

## Shapes

Rectilinear print geometry: zero border-radius on every element (the only exception is a 1px radius on the focus-visible outline so the hairline ring doesn't clip). Lines are hairlines — 0.5px CSS borders for rules (colophon double rule, head-rule, preset bracket), 0.75–1.4px SVG strokes on plates. The recurring silhouette is the engraved oval: the notehead and exact-position dots are ellipses rotated −14°, echo positions are small open circles, accidentals and the whole rest are built from bars and parallelograms. The selected preset carries an engraved three-sided bottom bracket (0.5px left/right/bottom borders, 4px tall), never a plain underline.

## Components

### Running Head (navigation)
- **Style:** two letterspaced uppercase SF labels ("TUNER", "FRETBOARD") joined by a 22px hairline rule; the whole row is the only navigation.
- **States:** inactive ink-3, hover ink-2, active full ink-1; no underlines, no backgrounds. Keyboard: `F` toggles views.

### Preset Row (chips)
- **Style:** seven Didot tabular figures (14.5px, 600) in a centered row, gap 15px; ink-3 at rest, ink-1 on hover.
- **Selected:** petrol figure with the engraved petrol bottom bracket (`::after`, 0.5px three-sided). Semantics: radiogroup; keys 1–7 and arrow keys cycle.

### Colophon (footer)
- **Structure:** double hairline rule (two 0.5px ink-3 lines 2px apart), the title-voice reference line, a factual one-line note beneath (Didot 13px ink-3), then the preset row and mic line.

### Mic Select (input)
- **Style:** a bare native `<select>` stripped to printed text — Didot 12.5px weight 500, ink-3, centered, no border or chrome, max-width 240px with ellipsis. Hover ink-2; focus-visible 1px petrol outline.

### Theme Toggle (button)
- **Style:** 14px inline-SVG half-moon circle mark in ink-3, filling to ink-1 on hover; lives in the titlebar corner. Keyboard: `D`.

### Buttons (general)
- All buttons are unstyled text/ink: no backgrounds, borders, or radii. Focus-visible is a 1px petrol outline offset 3px; plain focus shows nothing (pointer use is secondary to playing the instrument).

### Staff Meter (signature component)
- Five full-width hairlines 25¢ apart, center line heavier (1.4px full ink). The detected pitch is a rotated engraved ellipse (9.5×6.5, −14°) translating vertically ±50¢ via a 90ms ease-out transform; in tune it sits on the center line and turns petrol. "sharp"/"flat" words light from ink-3 to ink-1 past ±8¢; the mic level prints as a dynamics mark (`p`/`mp`/`mf`/`f`) at the staff's left foot. Idle state shows an engraved whole rest and the word "listening" in the same registration.

### Fretboard Plate (signature component)
- A luthier's measured drawing: 3px nut, 0.75px frets at true proportional spacing, six strings of graded weight with Didot labels, roman position numerals (III–XII). The detected pitch marks every exact string/fret position as a filled engraved ellipse (petrol when in tune); octave echoes (±12/24/36 MIDI) are 3.4px open circles in ink-3.

### Motion (applies to all components)
- Ink-only transitions: color/fill/stroke at 150–200ms ease; the notehead transform at 90ms ease-out; theme swap at 200ms. Nothing slides, bounces, scales, or fades geometry — fixed registration between all states.

## Do's and Don'ts

### Do:
- **Do** draw every gray from the mode's five-step ink ramp, and keep ink-3 as the floor for functional text.
- **Do** reserve petrol for the in-tune state, its hold, and the selected preset — nothing else.
- **Do** author every music symbol (notehead, accidental, rest, theme mark) as inline SVG built from bars, ovals, and hairlines.
- **Do** keep fixed registration: new states replace ink inside the same boxes (note block is a fixed 148px slot).
- **Do** set all changeable numbers in tabular figures, and all small Didot at weight 500–600.
- **Do** use 0.5px hairlines for CSS rules and 0.75–1.4px strokes for engraved plates.

### Don't:
- **Don't** use italics anywhere — user-pinned; the shipped CSS contains no `font-style: italic`.
- **Don't** add shadows, gradients, border-radius, chips, or filled panels; the page is flat ink on one ground.
- **Don't** introduce a second accent, green/red correctness colors, or ad-hoc grays outside the ramp.
- **Don't** use emoji, icon fonts, or system glyph characters for musical or UI symbols.
- **Don't** animate position or size of layout; motion is color/ink only (the sole transform is the notehead's vertical ride).
- **Don't** write editorializing copy; preset notes and labels state facts only (e.g. "endorsed by Verdi in 1884").
