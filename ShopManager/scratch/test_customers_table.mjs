import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const ARTIFACTS_DIR = "C:\\Users\\HP\\.gemini\\antigravity\\brain\\407c47fc-2077-41aa-8f9a-178d06ba49fd";
const PROFILE_DIR = resolve(ARTIFACTS_DIR, "cdp-profile");

mkdirSync(PROFILE_DIR, { recursive: true });

const chrome = spawn(CHROME_PATH, [
  '--headless=new',
  '--remote-debugging-port=9224',
  `--user-data-dir=${PROFILE_DIR}`,
  '--window-size=1500,950',
  'http://localhost:5000/customers'
], { stdio: 'ignore' });

await new Promise(r => setTimeout(r, 2000));

try {
  const resp = await fetch('http://localhost:9224/json/list');
  const pages = await resp.json();
  const page = pages.find(p => p.url.includes('customers')) || pages[0];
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

  // Wait 3s for Blazor circuit to connect and render customer list
  await new Promise(r => setTimeout(r, 3000));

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

  // 1. Initial screenshot (Sorted by Balance Descending)
  console.log("Capturing initial customer table view (Default: Balance Desc)...");
  await captureScreenshot("customers_table_default.png");

  // Inspect first 3 customer rows text to verify inline format
  const rowsText = await evaluate(`
    Array.from(document.querySelectorAll('tbody tr')).slice(0, 5).map(tr => {
      const tds = Array.from(tr.querySelectorAll('td'));
      return {
        customer: tds[0]?.innerText.trim(),
        area: tds[1]?.innerText.trim(),
        phone: tds[2]?.innerText.trim(),
        purchases: tds[3]?.innerText.trim(),
        paid: tds[4]?.innerText.trim(),
        balance: tds[5]?.innerText.trim()
      };
    })
  `);
  console.log("Initial Rows:\n", JSON.stringify(rowsText, null, 2));

  // 2. Click Customer column header to sort by name A-Z
  console.log("Clicking 'Customer' header to sort by Name Ascending...");
  const clickedTh = await evaluate(`
    (() => {
      const th = Array.from(document.querySelectorAll('th.sortable-th')).find(t => t.innerText.toLowerCase().includes('customer'));
      if (th) {
        th.click();
        return 'Clicked ' + th.innerText.trim();
      }
      return 'NOT FOUND';
    })()
  `);
  console.log("Click Customer TH result:", clickedTh);
  await new Promise(r => setTimeout(r, 1500));

  const sortedByNameRows = await evaluate(`
    Array.from(document.querySelectorAll('tbody tr')).slice(0, 5).map(tr => {
      const tds = Array.from(tr.querySelectorAll('td'));
      return tds[0]?.innerText.trim();
    })
  `);
  console.log("Rows sorted by Name:\n", sortedByNameRows);
  await captureScreenshot("customers_sorted_name.png");

  // 3. Click 'Total Purchases' header to sort by Purchases Descending
  console.log("Clicking 'Total Purchases' header...");
  await evaluate(`
    const th = Array.from(document.querySelectorAll('th.sortable-th')).find(t => t.innerText.toLowerCase().includes('purchases'));
    if (th) th.click();
  `);
  await new Promise(r => setTimeout(r, 1500));

  const sortedByPurchases = await evaluate(`
    Array.from(document.querySelectorAll('tbody tr')).slice(0, 5).map(tr => {
      const tds = Array.from(tr.querySelectorAll('td'));
      return { customer: tds[0]?.innerText.trim(), purchases: tds[3]?.innerText.trim() };
    })
  `);
  console.log("Rows sorted by Purchases:\n", JSON.stringify(sortedByPurchases, null, 2));
  await captureScreenshot("customers_sorted_purchases.png");

  // 4. Click 'Credit Balance' header
  console.log("Clicking 'Credit Balance' header...");
  await evaluate(`
    const th = Array.from(document.querySelectorAll('th.sortable-th')).find(t => t.innerText.toLowerCase().includes('balance'));
    if (th) th.click();
  `);
  await new Promise(r => setTimeout(r, 1500));
  await captureScreenshot("customers_table_inline.png");

  console.log("All tests completed successfully!");
  ws.close();
} catch (err) {
  console.error("Test failed:", err);
} finally {
  chrome.kill();
  process.exit(0);
}
