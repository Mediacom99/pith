# Milestone 2: files and folders

Goal: the launcher finds any file or folder in the configured folders (by default your whole home folder) as fast as
it finds apps, and acts on it from the keyboard: open (in the app set per type), reveal, copy, preview, zip, trash,
open in a terminal (`FEATURES.md` §4.2–4.4, decisions 15, 18–22). The `FEATURES.md` §1 targets
apply; step 8 works to them.

Status values: **done**, **in review** (built and tested, waiting for Edoardo), **in progress**, **todo**.

## 1. File index

Status: **done** (core library; the app uses it from step 2).
- `FileScanner` walks the roots with `fts` (physical, no stat, never crossing volumes) and reads names straight from
  it. Packages count as files.
- `IgnoreRules` covers names (`node_modules`), prefixes and suffixes (`.*`, `*.photoslibrary`), globs, and paths
  (`~/Library`).
- `FileIndex` is a tree in flat arrays: names, parents, depths, flags, keys in a `KeyStore`, plus an O(1) lookup by
  (parent, name hash). Paths are rebuilt only for results.
- Your home folder with the defaults: 35,627 entries, a 130–150 ms scan (warm cache) and 4.4 MB; 100k files take
  16 MB. A search takes 0.1–0.3 ms, spread over the cores.
- Covered by 17 tests: ignore rules, scanning real temporary folder trees, the tree's lookup, removal, compaction,
  boosts, and the engine.

## 2. Search across apps and files

Status: **done**.
- Each keystroke searches the apps synchronously and the files on the file engine's queue, then shows one list.
  Apps get a +24 head start (decision 19), and the history boosts both.
- The settings `folders`, `ignore` and `max_depth` (from step 4) set what's indexed; changing them rebuilds the
  index.
- File rows show the name and its folder after it, with icons per type (folder, per extension, an app's own) rendered
  on first sight off the main thread.
- Queries match word by word, in any order. For files, earlier words can match folders in the path (decision 23).
  Two or three words take 0.2–0.4 ms on the home folder.
- `recent` lists files and folders too; deleted ones are dropped from the history when it loads.
- Opening a file uses its `[open_with]` app or its default app (step 5), and a folder opens in Finder.
- Leaving ⌘K restores the results and selection without searching again.
- The table never rebuilds its cells: results reconfigure the cells on screen, and an empty list only hides them.

Covered by UI tests: merged results with folder detail, apps first on equal matches, files in `recent`, file actions.

## 3. Live updates

Status: **done**.
- The engine owns an FSEvents stream with per-file events on its roots, delivered straight onto its queue, with the
  ignore list's paths (`~/Library`) excluded at the source.
- An event under a folder that isn't indexed (hidden, ignored, too deep) is dropped with a hash lookup and no
  file-system call. Otherwise one `lstat` decides whether to add, update or remove, so repeated and out-of-order
  events are harmless.
- A folder that appears is scanned with its contents; dropped events trigger a rescan of that subtree. Events during
  a rebuild are buffered and replayed.
- Roots are resolved with `realpath`, because FSEvents reports real paths. Deleted files and folders are also dropped
  from the history.
- Covered by tests on real FSEvents: new files, folders moved in, deletions and renames (each picked up within about
  1 s), and ignored or too-deep items kept out.

## 4. Config

Status: **done**.
- `folders`, `ignore`, `max_depth`, `[actions] terminal` and `[open_with]` are parsed, documented in the template
  and tested.
- App names resolve by name (as listed, or the file name, any case), bundle id or path, on a worker, once the index
  knows the installed apps.
- An unknown app or type becomes a problem row: `open_with.md: can't find the app "…"`,
  `actions.terminal: can't find the app "…"`.

## 5. File and folder actions (features 12, 14)

Status: **done**.
- ⏎ opens a file in its `[open_with]` app: by extension, else the most specific matching type (`public.png` before
  `public.image`), else the default app. A folder opens in Finder.
- ⌘K on a file: Open, Reveal in Finder, Copy Path, Open With…, Copy File, Move to Trash.
- ⌘K on a folder: Open in Finder, Reveal in Finder, Copy Path, Open in Terminal (the `terminal` app), Copy Folder,
  Move to Trash.
- Open With… lists the apps LaunchServices offers for the file, filterable; ⏎ opens it with the chosen app.
- ⎋ steps back one level as it was, and ⌘K goes back to the search.
- Copying, revealing and trashing run on a worker. Trash asks no confirmation, since it's reversible.
- A Move to Trash or an open that fails posts a notification saying what failed and why (decision 32).
- Covered by tests: the resolver against real apps, type matching, action lists per kind, Open With… navigation. The
  clipboard and Trash actions aren't exercised, so tests never touch your clipboard or Trash.

## 6. Quick Look (feature 13)

Status: **done**.
- ⌘Y, or Space with an empty search field (decision 20), toggles a Quick Look preview of the selected file or
  folder; the preview sits one level above the launcher.
- The keyboard stays with the launcher: ↑/↓ move through the results and the preview follows; a row that isn't a
  file closes it. Quick Look's window takes the keyboard as it opens and as its file loads, and the panel takes it
  straight back while the preview is up.
- The preview keeps the file it was opened on, and follows only the user's moves (a key, a click, typing): a list
  refreshed by anything else closes it (`PreviewTarget`).
- ⎋ closes the preview before anything else. Dismissing the launcher closes it, and focus moving into the preview
  doesn't dismiss the launcher. A click in another app, or another app coming to the front, closes both.
- Tested: which rows can be previewed, `PreviewTarget`'s rule, and the panel's focus rules with a fake preview
  (`PanelFocusTests`). The real windows are checked before each release (`docs/RELEASING.md`).

## 7. Zip (feature 15)

Status: **done**.
- ⌘K → Zip on a file or folder runs `ditto -c -k --sequesterRsrc --keepParent` on a worker, so the launcher closes
  right away.
- Names follow Finder: `report.pdf.zip`, `Folder.zip`, then `… 2.zip`.
- When it finishes, a notification reads "Zipped: name.zip", and clicking it reveals the zip; a failure says why.
  macOS asks for notification permission the first time, alongside the zip rather than before it; without
  permission the zip simply appears.
- Tested on real folders: the zip unpacks to the same contents, taken names are numbered, failures are reported. The
  notification isn't exercised in tests.

## 8. Performance pass

Status: **in progress**. The targets are set (`FEATURES.md` §1, decision 83), the measuring tools built (8.1, with
the typist, decision 84) and the baseline measured (8.2): on screen, all four latencies miss their targets at both
paces. Next: 8.3.

Goal: meet the `FEATURES.md` §1 targets on screen, and show how time and memory grow with the files and clips.

How each change is made (AGENTS.md, Performance):
1. Measure before it, with the same tools and the same typing list.
2. Change one thing, and write down first what it should save.
3. Measure twice after it. Keep it only if it beats the difference between runs; otherwise undo it and say so here.
4. A test that fails without it, `make lint test`, snapshots unchanged pixel for pixel, and a check by hand of what it
   touches.
5. A trade-off (more memory for speed, a feature behaving differently) is Edoardo's call, recorded as a decision.

The parts:
- **8.1 Measuring tools:** done.
  - `make latency` (`Support/latency.py`): records Pith's log while Edoardo types, saves it in `.build/latency/`,
    then prints each latency's median, 19 times in 20 and slowest against the targets, with its delivery, update and
    draw, and the first use after a launch on its own. A keystroke counts as the clipboard's after ⌘⇧V, the
    launcher's after ⌘P. `make latency FILE=…` summarizes a recording again.
  - `Support/typing-list.txt`: 20 launcher queries (126 keystrokes: apps, settings, words, `*.pdf`, paths with Tab,
    one that finds nothing) and 20 ⌘⇧V, half with a short query.
  - `make bench`'s `GrowthBenchmark`: the same 44 keystrokes over made-up homes of 10k–500k files, and 12 over 1k,
    5k and 20k clips, 30 rounds after an uncounted warm-up. It splits the update (search, rows, tile) from drawing
    the whole panel, and the keystrokes that resize the panel from the rest. With 10 rounds two runs disagreed by up
    to 5 ms at 19 times in 20; with 30, by about 1.5 ms, and 0.2 ms at the median.
  - The typist (`Sources/Typist/`, decision 84): `make latency AUTO=1` has it type the list into the running Pith,
    once at 52 words a minute (a key every 231 ms, held 116 ms) and once at 100 (every 120 ms, held 104 ms), into one
    recording each, summarized apart. It posts key presses where a keyboard's enter, with the keys of the layout in
    use; before every key it asks the window server whether Pith's panel is up, and stops if it isn't or the mouse is
    used (a click, or the pointer moved more than 50 points: a nudge or a jittery mouse doesn't count). It starts 10 s
    after it's run. `typist --check` lists the keys each line presses, pressing none. About 3 minutes; it needs
    Accessibility access for the terminal app it runs in.
- **8.2 Baseline:** done. Off screen (`GrowthBenchmark`, 2026-11-30):
  - Files, the update: median 2.1 ms at 10k, 2.3 at 50k, 2.4 at 100k, 2.7 at 250k, 2.9 at 500k (50× the files, 1.4×
    the time); 19 times in 20 6.3, 7.3, 6.7, 5.8 and 7.2 ms. So ≤ 16 ms at 500k and no jumps are met, ≤ 5 ms up to
    100k is missed: the keystrokes that resize the panel (the list emptying or filling) take 7.6–8.9 ms 19 times in
    20, the others 4.9–5.4 ms up to 250k.
  - Drawing the whole panel: 3.7–3.9 ms at the median at every size (on screen, only what changed: 0.3 ms).
  - The clipboard, the update: median 0.06–0.25 ms, 19 times in 20 0.5 ms at 1k and 5k clips, 1.3 ms at 20k.
  - Memory: the file index 128–144 bytes a file (1.2 MB at 10k, 13 MB at 100k, 69 MB at 500k; the footprint
    +88 MB at 500k). Short clips about 130 bytes each (+2.5 MB for 20k); `make bench`'s month of real-length clips,
    6.9–9.4 MB for 5,000 (the footprint varies by a few MB between runs).
  - On screen (`make latency`, 2026-11-30): the installed 0.4.0 and the real index, Edoardo typing the list once (the
    first key 0.41 s after the panel opens, then one every 0.15 s, at the median), on an external display at 60 Hz,
    where a frame is 16.7 ms. Median and 19 times in 20, against the targets:
    - ⌘P → panel drawn (20): 22.6 ms and 26.2 ms (16, 33): the median is missed. The update is 21.7 ms of it.
    - ⌘⇧V → panel drawn (21): 26.6 ms and 28.1 ms: the median is missed. The update 22.7 ms, the draw 3.4 ms.
    - Keystroke, launcher (126): 11.3 ms and 27.5 ms (8, 16): both missed. Delivery 3.2 / 18.4 ms, update 5.3 /
      9.6 ms, draw 1.2 / 2.6 ms.
    - Keystroke, clipboard (20): 16.8 ms and 26.6 ms: both missed. Delivery 13.9 / 18.8 ms, update 1.6 / 5.1 ms,
      draw 1.5 / 2.8 ms.
    - Keys typed in the first 0.6 s after the panel opens wait about a frame before Pith's code sees them: 48 of 51
      have over 8 ms of delivery, 15 ms at the median. After 0.6 s the median is 2.1 ms, and 17 of 95 are over 8 ms.
      That's most of both keystroke tails, and the clipboard's median, whose short queries are typed right after ⌘⇧V.
  - On screen by the typist (`make latency AUTO=1`, 2026-11-30, the same build and display, two runs at each pace).
    Median and 19 times in 20, one run, then the other:
    - 52 words a minute: ⌘P 24.6 / 29.3 and 24.3 / 28.7 ms; ⌘⇧V 25.7 / 28.9 and 26.3 / 31.5 ms; a keystroke in the
      launcher 10.2 / 26.5 and 10.0 / 24.9 ms, in the clipboard 17.9 / 21.4 and 15.6 / 20.4 ms.
    - 100 words a minute: ⌘P 23.6 / 29.4 and 25.5 / 28.4 ms; ⌘⇧V 26.7 / 31.8 and 26.8 / 29.0 ms; a keystroke in the
      launcher 16.8 / 27.3 and 17.1 / 28.4 ms, in the clipboard 18.1 / 23.7 and 19.4 / 24.0 ms.
    - Two runs differ by 0.1–2.3 ms at the median and 0.3–2.8 ms 19 times in 20, by measure: a change counts when it
      beats that difference for the measures it changes.
    - Typing faster puts more keys in the first 0.6 s after the panel opens: a launcher keystroke's delivery is
      11.4–11.8 ms at the median at 100 words a minute, 2.1–2.9 ms at 52.
- **8.3 ⌘P and ⌘⇧V:** todo. Measured (8.2, the typist): ⌘P 23.6–25.5 ms at the median and 28.4–29.4 ms 19 times in
  20, 22–24 ms of it the update. Pith's part, filling the empty state and the rows, takes 0.3 ms off screen, so the
  rest is the window server. ⌘⇧V goes through the same code (`present`) and takes as long, so a fix should serve both.
  - Likely cause: the panel is resized on almost every show. It collapses when hidden and grows for the empty state,
    so ordering it in reallocates its surface.
  - To try: keep the window at its expanded size while hidden (only the content collapses), or pre-size it.
- **8.4 Keystrokes:** todo. Measured (8.2, the typist): in the launcher 10.0–10.2 ms at the median and 24.9–26.5 ms
  19 times in 20 at 52 words a minute, 16.8–17.1 and 27.3–28.4 ms at 100; in the clipboard 15.6–19.4 ms and
  20.4–24.0 ms.
  - Most of the tail is delivery, from the key press to Pith's code starting on it, which waits about a frame in the
    first 0.6 s after the panel opens; at 100 words a minute, most of the median too. Delivery covers macOS passing the key on, AppKit and the text field inserting
    it, and whatever the main thread is busy with first; the field editor's text services are already off
    (`searchEditor`). To find what happens in that 0.6 s: a Time Profiler trace (`xctrace`) of the installed app
    while typing right after ⌘P.
  - The update is 4.2–4.9 ms on screen, about 2 ms off screen at this size (8.2). The difference is the file results
    landing in a second main-thread turn, after AppKit has finished drawing the keystroke itself.
  - To try: time search versus waiting inside "update", and show the apps' results in the same turn, with the files
    merged right after.
  - Off screen, a keystroke that empties or fills the list resizes the panel, and costs about 1 ms more at the median
    and 3–4 ms more 19 times in 20 (8.2): the same resizing as ⌘P's. Typing `*.pdf` emptied the list for four
    keys and so resized it twice; since decision 85 the list stays and narrows instead.
- **8.5 Memory:** todo. List what the memory holds and what needs it, and check growth over a week: 48 MB after one
  use of 0.4.0, 63 MB after two days of the step 4 build, which milestone 3 put down to Quick Look's panel (decision
  72); to confirm.
- **8.6 Publishing the numbers:** todo. The README and the site show how time and memory grow with files and clips,
  with the Mac and conditions they were measured on, and claim nothing that isn't measured.
