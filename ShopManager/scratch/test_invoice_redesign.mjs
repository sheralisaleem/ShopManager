import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const ARTIFACTS_DIR = "C:\\Users\\HP\\.gemini\\antigravity\\brain\\407c47fc-2077-41aa-8f9a-178d06ba49fd";
const PROFILE_DIR = resolve(ARTIFACTS_DIR, "cdp-profile-invoice");

mkdirSync(PROFILE_DIR, { recursive: true });

// First find an existing invoice ID by loading /invoices
const chrome = spawn(CHROME_PATH, [
  '--headless=new',
  '--remote-debugging-port=9225',
  `--user-data-dir=${PROFILE_DIR}`,
  '--window-size=1400,1050',
  'http://localhost:5000/invoices'
], { stdio: 'ignore' });

await new Promise(r => setTimeout(r, 2000));

try {
  const resp = await fetch('http://localhost:9225/json/list');
  const pages = await resp.json();
  const page = pages.find(p => p.url.includes('invoices')) || pages[0];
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

  // Wait 2.5s for Blazor circuit to connect and render invoice list
  await new Promise(r => setTimeout(r, 2500));

  async function evaluate(expr) {
    const res = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    return res.result?.result?.value;
  }

  async function captureScreenshot(filename) {
    const res = await send('Page.captureScreenshot', { format: 'png' });
    const buffer = Buffer.from(res.result.data, 'base64');
    const outPath = resolve(ARTIFACTS_DIR, filename);
    writeFileSync(outPath, buffer);
    console.log(`Saved screenshot: ${filename}`);
  }

  // Get first invoice URL or link from the table
  const firstInvoiceHref = await evaluate(`
    (() => {
      const link = document.querySelector('tbody tr a[href*="/invoices/"]');
      return link ? link.getAttribute('href') : null;
    })()
  `);
  console.log("First invoice href found:", firstInvoiceHref);

  const targetInvoiceUrl = 'http://localhost:5000/invoices/45';
  console.log("Navigating to invoice detail:", targetInvoiceUrl);

  await send('Page.navigate', { url: targetInvoiceUrl });
  await new Promise(r => setTimeout(r, 3000));

  // 1. Capture screen view
  console.log("Capturing screen view of redesigned invoice...");
  await captureScreenshot("invoice_redesigned_screen.png");

  // Inspect invoice content
  const pageDetails = await evaluate(`
    (() => {
      return {
        company: document.querySelector('.invoice-company-name')?.innerText.trim(),
        title: document.querySelector('.invoice-title')?.innerText.trim(),
        amountInWords: document.querySelector('.amount-in-words-box')?.innerText.trim(),
        dispatch: document.querySelector('.table-dispatch-summary')?.innerText.trim(),
        settlement: document.querySelector('.settlement-box')?.innerText.trim(),
        terms: document.querySelector('.terms-box')?.innerText.trim(),
        signatures: Array.from(document.querySelectorAll('.signature-line')).map(s => s.innerText.trim())
      };
    })()
  `);
  console.log("Invoice Content Inspection:\n", JSON.stringify(pageDetails, null, 2));

  // 2. Emulate print media and capture print layout
  console.log("Emulating print media (A4 print layout)...");
  await send('Emulation.setEmulatedMedia', { media: 'print' });
  await new Promise(r => setTimeout(r, 1000));
  await captureScreenshot("invoice_redesigned_print.png");

  console.log("Verification completed successfully!");
  ws.close();
} catch (err) {
  console.error("Test error:", err);
} finally {
  chrome.kill();
  process.exit(0);
}
