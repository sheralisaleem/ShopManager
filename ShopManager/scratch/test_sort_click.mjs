import { spawn } from 'node:child_process';
import { resolve } from 'node:path';

const CHROME_PATH = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const ARTIFACTS_DIR = 'C:\\Users\\HP\\.gemini\\antigravity\\brain\\407c47fc-2077-41aa-8f9a-178d06ba49fd';
const PROFILE_DIR = resolve(ARTIFACTS_DIR, 'cdp-profile-test');

const chrome = spawn(CHROME_PATH, [
  '--headless=new',
  '--remote-debugging-port=9226',
  '--user-data-dir=' + PROFILE_DIR,
  'http://localhost:5000/customers'
], { stdio: 'ignore' });

await new Promise(r => setTimeout(r, 2000));

try {
  const resp = await fetch('http://localhost:9226/json/list');
  const pages = await resp.json();
  const page = pages[0];
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  let id = 1;
  const pending = new Map();
  ws.onmessage = e => {
    const d = JSON.parse(e.data);
    if (d.id && pending.has(d.id)) {
      pending.get(d.id)(d);
      pending.delete(d.id);
    }
  };
  await new Promise(r => ws.onopen = r);
  function send(method, params = {}) {
    return new Promise(res => {
      const msgId = id++;
      pending.set(msgId, res);
      ws.send(JSON.stringify({ id: msgId, method, params }));
    });
  }
  await send('Page.enable');
  await send('Runtime.enable');

  // Wait 4 seconds for circuit connection
  await new Promise(r => setTimeout(r, 4000));

  const r1 = await send('Runtime.evaluate', {
    expression: 'document.querySelectorAll("th.sortable-th").length',
    returnByValue: true
  });
  console.log('Sortable THs found:', r1.result?.result?.value);

  // Check initial first customer
  const initialFirst = await send('Runtime.evaluate', {
    expression: 'document.querySelector("tbody tr td a")?.innerText',
    returnByValue: true
  });
  console.log('Initial first customer:', initialFirst.result?.result?.value);

  // Click on Customer TH
  const clickRes = await send('Runtime.evaluate', {
    expression: `
      const th = document.querySelector('th.sortable-th');
      th.click();
      'clicked ' + th.innerText.trim();
    `,
    returnByValue: true
  });
  console.log('Click result:', clickRes.result?.result?.value);

  // Wait 2s for server circuit roundtrip
  await new Promise(r => setTimeout(r, 2000));

  const afterFirst = await send('Runtime.evaluate', {
    expression: 'document.querySelector("tbody tr td a")?.innerText',
    returnByValue: true
  });
  console.log('After click first customer:', afterFirst.result?.result?.value);

  // Also check all customer names in order
  const allNames = await send('Runtime.evaluate', {
    expression: 'Array.from(document.querySelectorAll("tbody tr td a")).slice(0, 10).map(a => a.innerText.trim())',
    returnByValue: true
  });
  console.log('Top 10 customer names:', allNames.result?.result?.value);

  ws.close();
} finally {
  chrome.kill();
  process.exit(0);
}
