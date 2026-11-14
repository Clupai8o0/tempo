// usage: node tempo_cdp.mjs "<js expression>" ; evaluates in the first Tempo tab, prints result + console errors
const list = await (await fetch("http://localhost:9446/json")).json();
const page = list.find(p => p.type === "page" && p.url.includes(process.env.PAGE || "8793/index.html"));
const ws = new WebSocket(page.webSocketDebuggerUrl);
let id = 0; const pending = new Map(); const errs = [];
ws.onmessage = m => { const d = JSON.parse(m.data);
  if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); }
  if (d.method === "Runtime.exceptionThrown") errs.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text);
  if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errs.push(d.params.args.map(a => a.value || a.description).join(" ")); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
await new Promise(r => ws.onopen = r);
await send("Runtime.enable");
// A tab behind others is hidden, and Chrome slows a hidden page's timers to one a minute after 5 min, so test waits crawl.
await send("Page.bringToFront");
// Background tabs never get focus, so blur-driven commits and focus() silently fail; emulate focus.
await send("Emulation.setFocusEmulationEnabled", { enabled: true });
// Optional VW=320 env: emulate a narrow phone (headless windows stop at 500px).
if (process.env.VW) {
  await send("Emulation.setDeviceMetricsOverride", { width: Number(process.env.VW), height: 800, deviceScaleFactor: 2, mobile: true });
}
const res = await send("Runtime.evaluate", { expression: process.argv[2], awaitPromise: true, returnByValue: true });
await new Promise(r => setTimeout(r, Number(process.argv[3] || 300)));
console.log(JSON.stringify(res.result?.result?.value ?? res.result?.exceptionDetails?.exception?.description ?? res.result));
if (errs.length) console.log("ERRORS:", errs);
ws.close();
