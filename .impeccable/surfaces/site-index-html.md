---
version: 1
slug: "site-index-html"
primary_target: "site/index.html"
related_targets: ["Makefile","site/why.html","site/speed.html","site/config.html","site/site.css","site/site.js"]
---

# Surface: the landing page

Scope: pith.edoardobertoli.xyz, the front page, with three reading pages beside it (why.html, speed.html, config.html). Mode: Persuade for the front page, Read for the others.

- **Audience:** a sceptical Mac user arriving from a link (Hacker News, Reddit, LinkedIn, a friend), usually on a laptop.
- **Job and action:** believe "the launcher, and nothing else", then copy `curl -fsSL https://pith.edoardobertoli.xyz/install.sh | sh` and press ⌘P. Pith.dmg is the quiet alternative (Open Anyway steps on why.html).
- **Proof:** the real panel snapshots (`mixed`, `recent`, `actions`, `clipboard-text`, light and dark) and measured numbers only; speed.html shows every target, including the three that miss, dated with the machine. No testimonials, no invented claims.
- **Constraints:** static files served by the Worker (`Support/wrangler.toml`); `site.css` and `site.js` are shared by all four pages; no claims beyond `FEATURES.md` and the measurements.
- **Answers (Edoardo, 2026-12-08):** the old pin ("copy Raycast's landing page") is withdrawn; the page felt like AI slop. Lead with scope, prove with numbers. Quiet and static: ⌘C copies the install line, ⌘P / ⌘K / ⌘⇧V switch the snapshot only when pressed, nothing plays by itself. Feels wrong: a SaaS template, length, gimmicks, bloggy or artsy pages, AI slop.
- **Phones:** the same content stacked and left-aligned, with a line saying Pith is a Mac app; the panel shows its left part at three quarters of its size, so it stays readable; Speed's table puts the 19-in-20 numbers under the median.

## Direction contract

THESIS: Pith is the launcher and nothing else, so its page is one screen centred like the panel itself: what it is, the line that installs it, the real panel, the numbers. It refuses the category's long scroll of feature rows, grids and testimonials.

OWN-WORLD: Stage on the web. macOS neutrals only (ground #ECECEC / #141414, label at 85 %, quiet #616161 / #A1A1A1), SF Pro, key caps as the one component language, the real panel snapshots at their real size. No accent, no gradient, no serif; the only hues are the Speed page's missed and met words, always written out.

STORY: A visitor from a link reads "the launcher, and nothing else", sees the real panel, copies the install line, pastes it in Terminal and presses ⌘P. Who wants more opens Why, Speed or Config.

FIRST VIEWPORT: a quiet bar (icon, Pith; Why, Speed, Config, GitHub); centred, the headline and one sentence with the two chords; the install line with its ⌘C Copy key, the page's one solid control; "Paste it in Terminal, then press ⌘P"; the real panel, up to 680 px and sized to fit the screen's height; one line of measured numbers. ⌘C, ⌘P, ⌘K and ⌘⇧V work when pressed and teach nothing.

FORM: centred stack, first on my ordered list of seven; the roll (63228144) assigned the fourth, a split; Edoardo chose the centred stack over it.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, and DESIGN.md
