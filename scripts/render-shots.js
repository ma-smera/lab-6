// Renders screenshots/raw/*.txt (real terminal output captured by run-lab.ps1)
// into PowerShell-window style PNG screenshots using headless Microsoft Edge.
// Also wraps the browser screenshots (16/18/20) in a simple address-bar frame.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const root = path.resolve(__dirname, '..');
const rawDir = path.join(root, 'screenshots', 'raw');
const outDir = path.join(root, 'screenshots');
const tmpDir = path.join(require('os').tmpdir(), 'lab6-render');
fs.mkdirSync(tmpDir, { recursive: true });
const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const expandTabs = line => {
  let out = '';
  for (const ch of line) {
    if (ch === '\t') out += ' '.repeat(8 - (out.length % 8));
    else out += ch;
  }
  return out;
};

const CHAR_W = 7.7, LINE_H = 19, TITLE_H = 34, PAD = 18;

function shoot(htmlFile, pngFile, w, h) {
  execFileSync(EDGE, [
    '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run',
    `--user-data-dir=${path.join(tmpDir, 'profile')}`,
    '--force-device-scale-factor=2',
    `--window-size=${w},${h}`,
    `--screenshot=${pngFile}`,
    'file:///' + htmlFile.replace(/\\/g, '/'),
  ], { stdio: 'ignore' });
}

function terminalHtml(lines, width) {
  const body = lines.map(l => {
    const m = l.match(/^(PS [^>]*>)( ?)(.*)$/);
    if (m) return `<span class="p">${esc(m[1])}</span>${m[2]}<span class="c">${esc(m[3])}</span>`;
    return esc(l);
  }).join('\n');
  return `<!doctype html><html><head><meta charset="utf-8"><style>
    html,body{margin:0;background:#0c0c0c;}
    .win{width:${width}px;}
    .bar{height:${TITLE_H}px;background:#1f1f1f;color:#ddd;font:13px "Segoe UI",sans-serif;display:flex;align-items:center;padding:0 12px;box-sizing:border-box;gap:10px}
    .tab{background:#0c0c0c;padding:7px 14px;border-radius:6px 6px 0 0;margin-top:6px}
    .dots{margin-left:auto;letter-spacing:14px;color:#aaa}
    pre{margin:0;padding:${PAD}px;color:#cccccc;font:13.9px/${LINE_H}px Consolas,"Cascadia Mono",monospace;white-space:pre;}
    .p{color:#cccccc}.c{color:#f9f1a5}
  </style></head><body><div class="win"><div class="bar"><span class="tab">&#9655;_ Windows PowerShell</span><span class="dots">&#8212; &#9744; &#10005;</span></div><pre>${body}</pre></div></body></html>`;
}

for (const f of fs.readdirSync(rawDir).filter(f => f.endsWith('.txt')).sort()) {
  const lines = fs.readFileSync(path.join(rawDir, f), 'utf8').replace(/\r/g, '').split('\n').map(l => expandTabs(l).replace(/\s+$/, ''));
  const maxLen = Math.max(...lines.map(l => l.length));
  const width = Math.round(Math.min(Math.max(maxLen * CHAR_W + PAD * 2 + 10, 820), 1800));
  const height = TITLE_H + PAD * 2 + lines.length * LINE_H + 4;
  const html = path.join(tmpDir, f.replace('.txt', '.html'));
  fs.writeFileSync(html, terminalHtml(lines, width));
  shoot(html, path.join(outDir, f.replace('.txt', '.png')), width, height);
  console.log('rendered', f, width + 'x' + height);
}

// Frame browser screenshots with the real URL that was opened
for (const name of ['16-app-v1', '18-app-v2', '20-app-rollback']) {
  const src = path.join(outDir, name + '.png');
  if (!fs.existsSync(src)) continue;
  const b64 = fs.readFileSync(src).toString('base64');
  const html = path.join(tmpDir, name + '-frame.html');
  fs.writeFileSync(html, `<!doctype html><html><head><meta charset="utf-8"><style>
    html,body{margin:0;background:#dee1e6}
    .bar{height:44px;display:flex;align-items:center;gap:12px;padding:0 14px;font:14px "Segoe UI",sans-serif;color:#333}
    .url{flex:1;background:#fff;border-radius:16px;padding:6px 14px}
    img{display:block;width:1200px;height:700px}
  </style></head><body><div class="bar"><span>&#8592; &#8594; &#10227;</span><span class="url">localhost:30080</span></div><img src="data:image/png;base64,${b64}"></body></html>`);
  shoot(html, path.join(outDir, name + '-browser.png'), 1200, 744);
  console.log('framed', name);
}
