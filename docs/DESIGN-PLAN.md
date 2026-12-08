# Design plan

Goal: a deliberate look for every surface in `FEATURES.md`, done through the impeccable skill (decisions 24–27).

- **Built, in the design:** the search bar and the tile; the app, file, folder and command rows; the empty states; the
  ⌘K actions and Open With…; config problems; the clipboard (§5), from its brief.
- **Still to build:** the calculator row (§6) and the clipboard's text editor (§5, decision 36). Each gets a design
  brief that its milestone builds from. Milestone 4's additions (System Settings pages, `*.pdf`, paths) reuse the
  launcher's rows and tile; its step 5 reviewed them.
- **What doesn't change:** the speed targets (`FEATURES.md` §1: ⌘P and each keystroke drawn within about a frame),
  and an opaque panel with no animation and no blur.

This plan runs alongside the milestone plans. Step 7 comes before step 6, and step 6 starts with the clipboard,
milestone 3 (decision 31).

Status values: **done**, **in review** (built and tested, waiting for Edoardo), **in progress**, **todo**.

## 1. Snapshots

Status: **done**.
- `make snapshots` draws the panel, off screen, into `docs/snapshots/`: each launcher and clipboard state, in light and
  dark.
- The files come out the same on every run, apart from faint icon-pixel noise from the system's icon cache, so git
  shows only real changes.

## 2. Product context

Status: **done**.
- `/impeccable init` wrote `docs/PRODUCT.md`: the users, purpose, positioning and constraints.
- Its platform is `ios`, and a macOS section overrides the iPhone rules: keyboard, one panel, fixed type sizes, no
  materials or motion, and snapshots for screenshots.
- The audience is Edoardo first and others later, with WCAG AA contrast plus the keyboard as the accessibility bar
  (decision 27).

## 3. Critique and audit

Status: **done**. `/impeccable critique` (25/40) and `/impeccable audit` (15/20, then 16/20 after the fix below), on the
snapshots and the code, against decision 27's bar; the reports are in `.impeccable/`, not committed.
- Fixed here: Force Quit waits for a second ⏎ (decision 28), and rows no longer fade in when a list on screen grows
  (`rowsAddedToAListOnScreenShowAtOnce`).
- The rest (the dark selection's contrast, the ⌘K context, what ⏎ and ⌘K do, the corners and dark-mode edge) went to
  steps 4 and 5, which closed them; a failed Move to Trash went to step 7.
- Outside the bar: VoiceOver hears nothing as the selection moves, and the symbols ignore Increase Contrast.

## 4. Visual direction

Status: **done**: Edoardo picked Stage (decision 29), from four directions Claude drew as local HTML mockups (Native
Tahoe, rofi-dense, Raycast-like, Stage).
- Stage: a tile under the search bar shows what ⏎ will act on (the item, the calculator's answer, the clipboard
  preview) with the keys for ⏎ and ⌘K, over a compact list. The selected row has a quiet fill and ends in ↩. Color
  only for meaning: red for Force Quit, orange for a config problem.
- The direction contract is in `.impeccable/surfaces/` (committed), for impeccable's later passes.

## 5. The launcher in the new design

Status: **done**. Stage is built, reviewed, documented and installed: the values are in `docs/ARCHITECTURE.md`'s
Visual decisions, and the system in `docs/DESIGN.md`.
- Contrast, measured on the snapshots: quiet text 4.75:1 at worst (the folder on the dark selection), ↩ 9.4:1 light
  and 8.4:1 dark, Force Quit's red 4.7:1 and 4.9:1, the problem's orange 4.9:1.
- The panel's and the tile's rounded backgrounds are layer properties: drawn on the CPU they cost 1.4 ms per keystroke.
- The tile's 96 px icons take 5.9 MB, one per app. Edoardo kept them rendered ahead of time: rendering on demand would
  save ~5 MB but could show a result's big icon a frame late.

## 6. Briefs for the planned surfaces

Status: **done** for the clipboard, **todo** for the calculator.
- Clipboard: `docs/BRIEF-CLIPBOARD.md`, confirmed by Edoardo; `docs/MILESTONE-3.md` builds it. Shaped with him: what he copies (text, links, images,
  files), that he mostly wants the last few copies, and decisions 33–36 (newest first, ⌘⇧V, concealed copies
  skipped, the editor after milestone 3).
- Calculator: run `/impeccable shape` for its row when its milestone comes. The text editor gets its own brief after
  milestone 3 (decision 36).
- Their milestone plans point to the briefs.

## 7. Polish

Status: **done**. Polish, clarify and harden passes, checked by Edoardo in the installed app.
- **Harden:** an action that fails after the panel closes posts a notification saying what failed and why, and a
  click reveals the item (decision 32).
- **Copy:** Escape's key cap reads "esc"; commands say "Pith command" on the tile; problems say what Pith does
  meanwhile ("so the settings stay as they were", "so it's still "cmd+p"").
- **Contrast:** the key caps' glyphs use the Key color shared with the row's ↩ (8.8:1 light, 7.4:1 dark on a cap).

## 8. The landing page

Status: **in review**, on `site/redesign` (decision 86). The Raycast-shaped page is replaced by one screen and three
reading pages, all in Stage's web world (`site/site.css`, `site/site.js`); the direction contract is in
`.impeccable/surfaces/site-index-html.md`.
- **Front page (`index.html`):** centred like the panel: "The launcher, and nothing else.", one sentence with ⌘P and
  ⌘⇧V, the Terminal line with its ⌘C Copy key (the one solid control), "Paste it in Terminal, then press ⌘P", the real
  panel (`mixed`), sized to fit the screen's height up to 680 px, and one line of measured numbers linking to Speed. It
  fits one screen at 1280×800. ⌘C copies the line; ⌘P, ⌘K and ⌘⇧V show `recent`, `actions` and `clipboard-text`, only
  when pressed; the page's key caps go down while pressed. Phones get the same, stacked, with a line saying Pith is a
  Mac app.
- **Why (`why.html`):** Edoardo's note, what's next, and the questions (curl | sh, Pith.dmg with Open Anyway, notarizing,
  updates, trying it beside another launcher, the alternatives, safety, Claude).
- **Speed (`speed.html`):** every target from `FEATURES.md` §1 against its measurement (30 November 2026, 0.4.0), with
  the three that miss marked, and where the time goes.
- **Config (`config.html`):** every setting with its default and an anchor, the whole file to copy, and uninstalling.
- **Process:** impeccable's shape interview, a structure roll (it assigned a split; Edoardo kept the centred layout),
  a code-led build, the detector (radii fixed to the scale; the new type sizes and the Speed page's missed and met
  colors are recorded in `DESIGN.md`'s Website section by the documenter, merged with the panel's system), and its
  finish review over three rounds.
