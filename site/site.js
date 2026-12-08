// Shared by every page: the Copy buttons, ⌘C for the page's install line, keys that go down when pressed, and spoken
// names for the key symbols.
const status = document.getElementById('status');
const timers = new WeakMap();

function say(text) {
  if (!status) return;
  status.textContent = '';
  requestAnimationFrame(() => { status.textContent = text; });
}

async function copyFrom(button) {
  const source = document.getElementById(button.dataset.copy);
  const label = button.querySelector('.label');
  clearTimeout(timers.get(button));
  try {
    await navigator.clipboard.writeText(source.textContent.trim());
    label.textContent = 'Copied';
    say('Copied. Paste it in Terminal.');
  } catch {
    // The clipboard refused: select the text, so ⌘C copies it by hand.
    const range = document.createRange();
    range.selectNodeContents(source);
    getSelection().removeAllRanges();
    getSelection().addRange(range);
    label.textContent = 'Selected';
    say('Selected. Press Command C to copy it.');
  }
  timers.set(button, setTimeout(() => { label.textContent = 'Copy'; }, 1800));
}

document.querySelectorAll('[data-copy]').forEach(b => b.addEventListener('click', () => copyFrom(b)));

// The caps on the page for a chord go down while it's pressed, then come back up.
const glyph = { Meta: '⌘', Shift: '⇧', Alt: '⌥', Control: '⌃', Enter: '⏎', Tab: '⇥' };
function press(e) {
  const keys = new Set([e.metaKey && '⌘', e.shiftKey && '⇧', glyph[e.key] || e.key.toUpperCase()].filter(Boolean));
  document.querySelectorAll('kbd').forEach(k => {
    if (!keys.has(k.textContent.trim())) return;
    k.classList.add('down');
    setTimeout(() => k.classList.remove('down'), 120);
  });
}

addEventListener('keydown', e => {
  if (e.metaKey) press(e);
  // ⌘C with nothing selected copies the install line, as Pith would.
  if (e.metaKey && !e.shiftKey && !e.altKey && !e.ctrlKey && e.key.toLowerCase() === 'c' && getSelection().toString() === '') {
    const main = document.querySelector('.install [data-copy]');
    if (!main) return;
    e.preventDefault();
    copyFrom(main);
  }
});

// Screen readers read ⌘ ⇧ ⏎ as symbols: give each its name.
const names = { '⌘': 'Command', '⇧': 'Shift', '⌥': 'Option', '⌃': 'Control', '⏎': 'Return', '⇥': 'Tab', '⌫': 'Delete' };
document.querySelectorAll('kbd').forEach(k => {
  const name = names[k.textContent.trim()];
  if (!name) return;
  k.setAttribute('aria-hidden', 'true');
  const sr = document.createElement('span');
  sr.className = 'sr';
  sr.textContent = name + ' ';
  k.after(sr);
});
