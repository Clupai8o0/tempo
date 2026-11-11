/* Flow board kit. Journey files (flow/j-*.js) build static screens from these helpers and the
   class names in tempo.css (copied from index.html), then register with J({...}).
   Screens are plain HTML strings: no state, no events. */
"use strict";

const T = {};

T.ICONS = {
  home: '<path d="M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z"/>',
  book: '<path d="M4 4.5A1.5 1.5 0 0 1 5.5 3H20v15H5.5A1.5 1.5 0 0 0 4 19.5z"/><path d="M4 19.5A1.5 1.5 0 0 0 5.5 21H20v-3"/>',
  dumbbell: '<path d="M6.5 6.5v11M17.5 6.5v11M3.5 9v6M20.5 9v6M6.5 12h11"/>',
  chart: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  trophy: '<path d="M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0z"/><path d="M17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3"/>',
  flame: '<path d="M12 22c4 0 7-2.7 7-6.8 0-3.9-2.9-6.4-4.5-9.2-.6 2.3-1.8 3.6-3 4.2C11.6 7 10.8 4.3 8.7 2 8.4 6.6 5 9.4 5 15.2 5 19.3 8 22 12 22z"/>',
  check: '<path d="M5 12.5 10 17.5 19 7"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  minus: '<path d="M5 12h14"/>',
  lock: '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
  bolt: '<path d="M13 2 4 14h7l-1 8 9-12h-7z"/>',
  star: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  compass: '<circle cx="12" cy="12" r="9"/><path d="m15.5 8.5-2 5-5 2 2-5z"/>',
  weight: '<path d="M6 8h12l2 12H4z"/><circle cx="12" cy="5" r="2"/>',
  calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  target: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>',
  sparkle: '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"/>',
  users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-4-6"/>',
  chevron: '<path d="m9 6 6 6-6 6"/>',
  back: '<path d="m15 6-6 6 6 6"/>',
  body: '<circle cx="12" cy="4.5" r="2"/><path d="M12 7v7M8 10l4-1 4 1M9.5 21l2.5-7 2.5 7"/>',
  wand: '<path d="m4 20 11-11M14 4v3M18.5 5.5l-2 2M20 10h-3M12.5 9.5l2 2"/>',
  arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
  bell: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21a2 2 0 0 0 4 0"/>',
  chat: '<path d="M4 5h16v11H9l-5 4z"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
  pause: '<path d="M8 5v14M16 5v14"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  heart: '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
  swap: '<path d="M4 8h13l-3-3M20 16H7l3 3"/>',
  link: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
  google: '<path d="M20.5 12.2c0-.6-.1-1.2-.2-1.7H12v3.3h4.8a4.1 4.1 0 0 1-1.8 2.7v2.2h2.9c1.7-1.6 2.6-3.9 2.6-6.5z"/><path d="M12 21c2.4 0 4.5-.8 5.9-2.2L15 16.6c-.8.5-1.8.9-3 .9a5.2 5.2 0 0 1-4.9-3.6H4.1v2.3A9 9 0 0 0 12 21z"/><path d="M7.1 13.9a5.4 5.4 0 0 1 0-3.5V8.1h-3a9 9 0 0 0 0 8.1z"/><path d="M12 6.6c1.3 0 2.5.5 3.4 1.3L18 5.4A9 9 0 0 0 4.1 8.1l3 2.3A5.2 5.2 0 0 1 12 6.6z"/>',
  note: '<path d="M6 3h9l4 4v14H6z"/><path d="M14 3v5h5M9 13h7M9 17h5"/>',
  wifi: '<path d="M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0"/><circle cx="12" cy="19.5" r="1"/>',
};
T.icon = (name, cls) => `<svg class="icon ${cls || ""}" viewBox="0 0 24 24" aria-hidden="true">${T.ICONS[name] || ""}</svg>`;
T.LOGO = '<svg viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 16h4l3-8 4 16 4-12 2 4h5"/></svg>';
T.esc = s => String(s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

/* Art: exercise figures and avatars in img/. Line art is black; class "ink" flips it on dark themes. */
T.ART = {
  squat: "squat-woman", deadlift: "deadlift-man", pushup: "pushup-nb", swing: "kettlebell-older",
  press: "press-wheelchair", pullup: "pullup-woman",
  handstand: "handstand-nb", bandrow: "bandrow-wheelchair", stretch: "stretch-older",
  woman: "avatar-woman", man: "avatar-man", nb: "avatar-nb", older: "avatar-older",
};
T.img = key => `img/${T.ART[key] || key}.webp`;
T.avatar = (key, cls) => key && key.length === 1
  ? `<span class="avatar ${cls || ""}"><span class="initials">${T.esc(key)}</span></span>`
  : `<span class="avatar ${cls || ""}"><img class="ink" src="${T.img(key || "woman")}" alt=""></span>`;

/* The tab bar. One config for every screen on the board; the middle slot is the Train button. */
T.TABS = [
  ["home", "Home", "home"], ["library", "Library", "book"], ["train", "Train", "dumbbell"],
  ["progress", "Progress", "chart"], ["you", "You", "trophy"],
];
T.tabbar = active => {
  const ti = Math.max(0, T.TABS.findIndex(t => t[0] === active));
  return `<div class="dock"><nav class="tabbar" aria-label="Main">
    ${active ? `<span class="tab-pill" style="--ti:${ti}"></span>` : ""}
    ${T.TABS.map(([id, label, ic]) => id === "train"
      ? `<button class="tab train" aria-label="Start workout"><span class="fab">${T.icon(ic)}</span></button>`
      : `<button class="tab" ${active === id ? 'aria-current="page"' : ""}>${T.icon(ic)}<span>${label}</span></button>`).join("")}
  </nav></div>`;
};

/* Top of a tab screen: logo, streak, avatar, then the big title. */
T.top = ({ title, sub, streak = 4, avatar = "woman", back = false, right = "" } = {}) => `<header class="top"><div class="top-row">
    ${back ? `<button class="icon-btn" aria-label="Back">${T.icon("back")}</button>` : `<span class="brand" aria-label="Tempo">${T.LOGO}</span>`}
    <div class="top-right">${right}${streak !== null ? `<span class="streak">${T.icon("flame", "sm")}${streak}</span>` : ""}${avatar ? T.avatar(avatar) : ""}</div></div>
    ${title ? `<h1>${title}</h1>` : ""}${sub ? `<p class="top-sub">${sub}</p>` : ""}</header>`;

T.secH = (title, aside) => `<div class="sec-h"><h3>${title}</h3>${aside ? `<span>${aside}</span>` : ""}</div>`;
T.btn = (label, { kind = "", ic = "", block = false } = {}) => `<button class="btn ${kind} ${block ? "block" : ""}">${label}${ic ? T.icon(ic) : ""}</button>`;
T.chip = (label, on) => `<button class="chip" aria-pressed="${!!on}">${label}</button>`;
T.opt = (label, on) => `<button class="opt" aria-pressed="${!!on}">${label}</button>`;
T.toggle = (label, sub, on) => `<div class="setting"><div><b>${label}</b>${sub ? `<small>${sub}</small>` : ""}</div><button class="toggle" role="switch" aria-checked="${!!on}" aria-label="${label}"></button></div>`;
T.ring = (pct, n) => `<span class="ring" style="--p:${pct}"><svg viewBox="0 0 100 100" aria-hidden="true"><circle class="trk" cx="50" cy="50" r="44"/><circle class="arc" cx="50" cy="50" r="44" pathLength="100"/></svg><span class="ring-in"><small>Level</small><b>${n}</b></span></span>`;
T.bar = v => `<div class="bar"><i style="--v:${v}"></i></div>`;

/* Wrappers. A tab screen scrolls under the dock; overlays sit on top of it. */
T.scroll = (html, cls) => `<div class="scroll ${cls || ""}"><main class="view">${html}</main></div>`;
T.screen = (html, { tab = null, overlay = "" } = {}) => `<div class="app">${T.scroll(html)}${tab ? T.tabbar(tab) : ""}${overlay}</div>`;
T.bare = html => `<div class="app">${html}</div>`;
T.sheet = html => `<div class="scrim open"></div><div class="sheet open"><div class="grab"></div><div class="sheet-body">${html}</div></div>`;
T.toast = (ic, title, sub) => `<div class="toast show"><span class="t-ico">${T.icon(ic, "sm")}</span><div>${title}${sub ? `<small>${sub}</small>` : ""}</div></div>`;
T.modal = html => `<div class="modal open"><div class="modal-card">${html}</div></div>`;

/* Journeys register here; flow.html renders them in file order. */
const JOURNEYS = [];
function J(j)
{
  JOURNEYS.push(j);
}

/* Journey-specific styles. Prefix every selector with the journey's class (e.g. .j03-) so files never collide. */
T.css = text => {
  const el = document.createElement("style");
  el.textContent = text;
  document.head.appendChild(el);
};

/* A workout set row, as in the prototype. kind: "" (open), "next" (accent check), "done", "pr", "ghost" (prescribed, not started). */
/* hold: true logs one number, seconds held, with no reps column. */
T.set = (n, w, r, { kind = "", unit = "kg", bw = false, hold = false } = {}) => {
  const cls = kind === "done" ? "done" : kind === "pr" ? "done pr" : "";
  const out = bw ? `BW<small>body</small>` : `${w}<small>${unit}</small>`;
  const reps = r === null ? `<span class="muted">-</span><small>reps</small>` : `${r}<small>reps</small>`;
  const check = kind === "next"
    ? `<button class="check" style="background:var(--accent);color:var(--on-accent)">${T.icon("check")}</button>`
    : `<button class="check">${T.icon(kind === "pr" ? "bolt" : "check")}</button>`;
  if (hold) {
    return `<div class="set ${cls}" style="grid-template-columns:18px 1fr 54px"><span class="n" ${kind === "next" ? 'style="color:var(--text)"' : ""}>${n}</span>
    <div class="step"><button>${T.icon("minus", "sm")}</button><output>${w === null ? '<span class="muted">-</span>' : w}<small>seconds</small></output><button>${T.icon("plus", "sm")}</button></div>${check}</div>`;
  }
  return `<div class="set ${cls}"><span class="n" ${kind === "next" ? 'style="color:var(--text)"' : ""}>${n}</span>
    <div class="step"><button ${bw ? "disabled" : ""}>${T.icon("minus", "sm")}</button><output>${out}</output><button ${bw ? "disabled" : ""}>${T.icon("plus", "sm")}</button></div>
    <div class="step"><button>${T.icon("minus", "sm")}</button><output>${reps}</output><button>${T.icon("plus", "sm")}</button></div>${check}</div>`;
};
/* Workout top bar: close, title and clock, a right slot. */
T.wkTop = (title, clock, right = "") => `<header class="wk-top"><button class="icon-btn" aria-label="Close">${T.icon("x")}</button>
  <div class="wk-title"><span>${title}</span><b class="clock">${clock}</b></div><span class="wk-xp">${right}</span></header>`;

T.goal = (done, target, line) => `<div class="goal"><div class="goal-dots">${Array.from({ length: target }, (_, i) => `<i class="${i < done ? "on" : ""}"></i>`).join("")}</div>
  <div><b>${done >= target ? "Week goal hit" : `${done} of ${target} this week`}</b><small>${line || ""}</small></div></div>`;
T.prline = (text, sub) => `<div class="prline">${T.icon("bolt")}${text}${sub ? ` <span>${sub}</span>` : ""}</div>`;
T.via = (who = "Claude", undo = true) => `<span class="via">${T.icon("chat")}Added via ${who}${undo ? ' <button type="button" style="font:inherit;color:inherit;background:none;border:0;padding:0;text-decoration:underline;text-underline-offset:2px">Undo</button>' : ""}</span>`;
T.lrow = (title, sub, { pic = "", ic = "", right = "", chev = true } = {}) => `<div class="lrow ${pic || ic ? "ic" : ""}">
  ${pic ? `<span class="pic"><img class="ink" src="${T.img(pic)}" alt=""></span>` : ic ? `<span class="pic">${T.icon(ic)}</span>` : ""}
  <div><b>${title}</b>${sub ? `<small>${sub}</small>` : ""}</div>${right || (chev ? T.icon("chevron", "sm") : "")}</div>`;
T.rest = (time, next) => `<div class="rest show"><svg viewBox="0 0 44 44" aria-hidden="true"><circle class="trk" cx="22" cy="22" r="18"/><circle class="arc" cx="22" cy="22" r="18" stroke-dasharray="113.1" stroke-dashoffset="40"/></svg>
  <span class="t">${time}</span>${next ? `<span class="next">${next}<small>next set</small></span>` : ""}<button>+15s</button><button>Skip</button></div>`;
T.foot = html => `<div class="wk-foot">${html}</div>`;
