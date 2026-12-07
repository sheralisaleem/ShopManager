import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const ARTIFACTS_DIR = "C:\\Users\\HP\\.gemini\\antigravity\\brain\\407c47fc-2077-41aa-8f9a-178d06ba49fd";
const PROFILE_DIR = resolve(ARTIFACTS_DIR, "cdp-profile");

mkdirSync(PROFILE_DIR, { recursive: true });

const chrome = spawn(CHROME_PATH, [
  '--headless=new',
  '--remote-debugging-port=9223',
  `--user-data-dir=${PROFILE_DIR}`,
  '--window-size=1440,900',
  'http://localhost:5000'
], { stdio: 'ignore' });

// Wait for Chrome to initialize
await new Promise(r => setTimeout(r, 2000));

try {
  const resp = await fetch('http://localhost:9223/json/list');
  const pages = await resp.json();
  const page = pages.find(p => p.url.includes('5000')) || pages[0];
  if (!page || !page.webSocketDebuggerUrl) {
    throw new Error("No debugger target found");
  }

  const ws = new WebSocket(page.webSocketDebuggerUrl);
  let id = 1;
  const pending = new Map();

  ws.onmessage = (event) => {
    const data = JSON.parse(event.data);
    if (data.id && pending.has(data.id)) {
      pending.get(data.id)(data);
      pending.delete(data.id);
    }
  };

  await new Promise(r => ws.onopen = r);

  function send(method, params = {}) {
    return new Promise(resolve => {
      const msgId = id++;
      pending.set(msgId, resolve);
      ws.send(JSON.stringify({ id: msgId, method, params }));
    });
  }

  await send('Page.enable');
  await send('Runtime.enable');

  // Wait 2.5s for Blazor WASM / Server circuit to connect and load metrics
  await new Promise(r => setTimeout(r, 2500));

  async function evaluate(expr) {
    const res = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    return res.result?.result?.value;
  }

  async function captureCard1(periodName) {
    const data = await evaluate(`
      (() => {
        const card = document.querySelector('.col-xl-3:first-child');
        if (!card) return null;
        const turnover = card.querySelector('.fs-4')?.innerText?.trim();
        const sub = card.querySelector('.text-muted.small')?.innerText?.trim();
        const profit = card.querySelector('.border-top span:first-child')?.innerText?.trim();
        const margin = card.querySelector('.border-top .badge')?.innerText?.trim();
        return { turnover, sub, profit, margin };
      })()
    `);

    // Capture screenshot
    const shot = await send('Page.captureScreenshot', { format: 'png' });
    if (shot.result?.data) {
      const buf = Buffer.from(shot.result.data, 'base64');
      writeFileSync(resolve(ARTIFACTS_DIR, `dashboard_${periodName.toLowerCase()}.png`), buf);
    }

    return data;
  }

  const periods = ['Day', 'Week', 'Month', 'Year'];
  const results = {};

  for (const p of periods) {
    // Click button matching text
    await evaluate(`
      (() => {
        const btns = Array.from(document.querySelectorAll('.col-xl-3:first-child button'));
        const btn = btns.find(b => b.innerText.trim() === '${p}');
        if (btn) btn.click();
      })()
    `);

    // Wait 500ms for Blazor state update
    await new Promise(r => setTimeout(r, 600));

    results[p] = await captureCard1(p);
    console.log(`[${p}]`, JSON.stringify(results[p]));
  }

  ws.close();
} catch (e) {
  console.error(e);
} finally {
  chrome.kill();
  process.exit(0);
}
