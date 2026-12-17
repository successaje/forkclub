// Fork Club web app: reads the chain through the lens realm's JSON API (a
// free render query) and signs actions with the Adena wallet. No backend.
"use strict";

const CFG = window.FORKCLUB_CONFIG;
const LABEL_KINDS = ["hide", "pin", "spam", "off-topic", "sensitive"];
const app = document.getElementById("app");
let account = null; // { address, ... } once Adena is connected

// ---------- chain access ----------

function b64encode(str) {
  const bytes = new TextEncoder().encode(str);
  let bin = "";
  bytes.forEach((b) => (bin += String.fromCharCode(b)));
  return btoa(bin);
}

function b64decode(b64) {
  const bin = atob(b64);
  const bytes = Uint8Array.from(bin, (c) => c.charCodeAt(0));
  return new TextDecoder().decode(bytes);
}

// render runs a free vm/qrender query and returns the realm's output.
async function render(pkgPath, path) {
  const res = await fetch(CFG.rpc, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      method: "abci_query",
      params: { path: "vm/qrender", data: b64encode(`${pkgPath}:${path}`) },
    }),
  });
  if (!res.ok) throw new Error(`RPC error ${res.status}`);
  const body = await res.json();
  const base = body.result && body.result.response && body.result.response.ResponseBase;
  if (!base) throw new Error("Unexpected RPC response");
  if (base.Error) {
    const log = (base.Log || "").split("\n").find((l) => l && !l.startsWith("--=")) || "query failed";
    throw new Error(log.slice(0, 200));
  }
  return base.Data ? b64decode(base.Data) : "";
}

async function api(route) {
  const out = JSON.parse(await render(CFG.lens, `api/${route}`));
  if (out && out.error) throw new Error(out.error);
  return out;
}

// call signs and broadcasts one MsgCall with Adena.
async function call(pkgPath, func, args) {
  if (!account) await connect();
  if (!account) throw new Error("Connect Adena first.");
  const res = await window.adena.DoContract(
    {
      messages: [{
        type: "/vm.m_call",
        value: { caller: account.address, send: "", pkg_path: pkgPath, func, args: args.map(String) },
      }],
      memo: "forkclub",
      networkInfo: { chainId: CFG.chainId, rpcUrl: CFG.rpc },
    },
    { isVisibleResult: false },
  );
  if (!res || res.status !== "success") {
    throw new Error((res && res.message) || "The transaction was not sent.");
  }
  return res.data;
}

// ---------- wallet ----------

async function connect() {
  if (!window.adena) {
    notify("Install the Adena wallet extension to post, fork or moderate. Reading works without it.", true);
    return;
  }
  const est = await window.adena.AddEstablish("Fork Club", [CFG.chainId]);
  if (est.status !== "success" && est.code !== 4001) {
    notify(est.message || "Adena did not connect.", true);
    return;
  }
  const acc = await window.adena.GetAccount();
  if (acc.status !== "success") {
    notify(acc.message || "Could not read the Adena account.", true);
    return;
  }
  account = acc.data;
  const btn = document.getElementById("connect");
  btn.textContent = short(account.address);
  btn.title = account.address;
  route();
}

// ---------- helpers ----------

function esc(s) {
  return String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

function short(addr) {
  return addr && addr.length > 14 ? `${addr.slice(0, 8)}…${addr.slice(-4)}` : addr || "";
}

function who(post) {
  return post.authorName ? `@${esc(post.authorName)}` : esc(short(post.author));
}

function plural(n, one, many) {
  return `${n} ${Number(n) === 1 ? one : many}`;
}

function clubHash(id) {
  return `#/c/${encodeURIComponent(id)}`;
}

function gnowebLink(path, text) {
  return `<a href="${esc(CFG.gnoweb + path)}" target="_blank" rel="noopener">${esc(text)}</a>`;
}

function realmURL(pkgPath) {
  return pkgPath.replace(/^gno\.land/, "");
}

// Safe, small markdown: escapes everything, then allows paragraphs, line
// breaks, `code`, **bold**, *italic* and http(s) links.
function md(text) {
  const inline = (s) =>
    esc(s)
      .replace(/`([^`]+)`/g, "<code>$1</code>")
      .replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>")
      .replace(/(^|[^*])\*([^*\s][^*]*)\*/g, "$1<em>$2</em>")
      .replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g, '<a href="$2" target="_blank" rel="noopener nofollow">$1</a>')
      .replace(/(^|[\s(])(https?:\/\/[^\s<)]+)/g, '$1<a href="$2" target="_blank" rel="noopener nofollow">$2</a>');
  return (text || "")
    .split(/\n{2,}/)
    .map((p) => `<p>${inline(p).replace(/\n/g, "<br>")}</p>`)
    .join("");
}

function notify(msg, isError) {
  const el = document.getElementById("notice");
  el.textContent = msg;
  el.className = isError ? "notice error" : "notice";
  el.hidden = false;
  clearTimeout(notify.timer);
  notify.timer = setTimeout(() => (el.hidden = true), isError ? 9000 : 5000);
}

// act runs a transaction, then refreshes the view once the chain has it.
async function act(label, fn) {
  try {
    notify(`${label}: waiting for your approval in Adena…`);
    await fn();
    notify(`${label}: done.`);
    await new Promise((r) => setTimeout(r, 1500));
    route();
  } catch (e) {
    notify(`${label} failed: ${e.message}`, true);
  }
}

function ask(titleText, fields) {
  // fields: [{ name, label, value, type, options, help }]
  return new Promise((resolve) => {
    const dlg = document.getElementById("modal");
    const form = document.getElementById("modal-form");
    form.innerHTML = `<h2>${esc(titleText)}</h2>` +
      fields.map((f) => {
        const id = `f-${f.name}`;
        let input;
        if (f.type === "textarea") {
          input = `<textarea id="${id}" name="${f.name}" rows="6">${esc(f.value || "")}</textarea>`;
        } else if (f.type === "select") {
          input = `<select id="${id}" name="${f.name}">${f.options.map((o) => `<option ${o === f.value ? "selected" : ""}>${esc(o)}</option>`).join("")}</select>`;
        } else if (f.type === "checkbox") {
          input = `<input id="${id}" name="${f.name}" type="checkbox" ${f.value ? "checked" : ""}>`;
          return `<label class="check" for="${id}">${input} ${esc(f.label)}</label>${f.help ? `<small>${esc(f.help)}</small>` : ""}`;
        } else {
          input = `<input id="${id}" name="${f.name}" value="${esc(f.value || "")}" autocomplete="off">`;
        }
        return `<label for="${id}">${esc(f.label)}</label>${input}${f.help ? `<small>${esc(f.help)}</small>` : ""}`;
      }).join("") +
      `<menu><button value="cancel" class="btn ghost">Cancel</button><button value="ok" class="btn primary">Continue</button></menu>`;
    dlg.onclose = () => {
      if (dlg.returnValue !== "ok") return resolve(null);
      const out = {};
      for (const f of fields) {
        const el = form.elements[f.name];
        out[f.name] = f.type === "checkbox" ? el.checked : el.value.trim();
      }
      resolve(out);
    };
    dlg.showModal();
  });
}

// ---------- actions ----------

async function compose(club, parent) {
  const r = await ask(parent ? "Reply" : "New thread", [
    { name: "body", label: "Your post (Markdown, up to 4,000 bytes)", type: "textarea",
      help: "Posts are permanent. You can retract one, but nobody can delete it." },
  ]);
  if (!r || !r.body) return;
  const spec = await api(`compose?club=${encodeURIComponent(club)}&parent=${parent || 0}`);
  await act(parent ? "Reply" : "New thread", () => call(spec.realm, spec.func, [...spec.args, r.body]));
}

async function fork(club) {
  const r = await ask("Fork this lens", [
    { name: "id", label: "Short ID (3-32 lowercase letters, digits or hyphens)", value: "" },
    { name: "name", label: "Display name", value: "" },
    { name: "inherit", label: "Keep this lens's labels so far", type: "checkbox", value: false },
  ]);
  if (!r || !r.id) return;
  await act("Fork", () => call(CFG.lens, "Fork", [club, r.id, r.name, r.inherit ? "true" : "false"]));
  location.hash = clubHash(r.id);
}

async function newClub() {
  const policies = (await api("policies")).map((p) => p.name);
  const r = await ask("Start a club", [
    { name: "id", label: "Short ID (3-32 lowercase letters, digits or hyphens)" },
    { name: "name", label: "Display name" },
    { name: "policy", label: "Policy", type: "select", options: policies, value: "open" },
  ]);
  if (!r || !r.id) return;
  await act("Start club", () => call(CFG.lens, "NewClub", [r.id, r.name, r.policy]));
  location.hash = clubHash(r.id);
}

async function label(club, post) {
  const r = await ask(`Label post #${post}`, [
    { name: "kind", label: "Label", type: "select", options: LABEL_KINDS, value: "hide" },
    { name: "reason", label: "Reason (public, optional)" },
  ]);
  if (!r) return;
  await act("Label", () => call(CFG.lens, "Label", [club, post, r.kind, r.reason]));
}

async function setPolicy(club, current) {
  const policies = (await api("policies")).map((p) => p.name);
  const r = await ask("Switch policy", [{ name: "policy", label: "Policy", type: "select", options: policies, value: current }]);
  if (!r || r.policy === current) return;
  await act("Switch policy", () => call(CFG.lens, "SetPolicy", [club, r.policy]));
}

// ---------- look ----------

const ICONS = {
  reply: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/></svg>',
  fork: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="6" cy="5" r="2"/><circle cx="18" cy="5" r="2"/><circle cx="12" cy="19" r="2"/><path d="M6 7v2a4 4 0 0 0 4 4h4a4 4 0 0 0 4-4V7M12 13v4"/></svg>',
  plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
  eyeOff: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17.9 17.9A10 10 0 0 1 12 20c-7 0-10-8-10-8a18 18 0 0 1 4.1-5.9M9.9 4.2A9 9 0 0 1 12 4c7 0 10 8 10 8a18 18 0 0 1-2.2 3.2M14.1 14.1a3 3 0 1 1-4.2-4.2M2 2l20 20"/></svg>',
  fold: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 15l5 5 5-5M7 9l5-5 5 5"/></svg>',
  eye: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s3-8 10-8 10 8 10 8-3 8-10 8S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>',
  back: '<svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M15 18l-6-6 6-6"/></svg>',
  tag: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20.6 13.4l-7.2 7.2a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8z"/><circle cx="7.5" cy="7.5" r="1"/></svg>',
  undo: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 7v6h6"/><path d="M21 17a9 9 0 0 0-15-6.7L3 13"/></svg>',
  stack: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2l9 5-9 5-9-5 9-5z"/><path d="M3 12l9 5 9-5M3 17l9 5 9-5"/></svg>',
  arrow: '<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 17L17 7M8 7h9v9"/></svg>',
  pin: '<svg viewBox="0 0 24 24" width="12" height="12" fill="currentColor"><path d="M16 3l5 5-3 1-4 4 1 5-2 2-4-4-5 5-1-1 5-5-4-4 2-2 5 1 4-4z"/></svg>',
};

// avatar draws a gradient disc unique to an address.
function avatar(addr, cls = "") {
  let h = 0;
  for (const ch of String(addr || "")) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  const a = h % 360, b = (a + 40 + ((h >> 9) % 80)) % 360;
  return `<span class="av ${cls}" style="--av:linear-gradient(135deg,hsl(${a} 70% 62%),hsl(${b} 70% 48%))" aria-hidden="true"></span>`;
}

function setNav(name) {
  document.querySelectorAll("[data-nav]").forEach((a) => a.classList.toggle("on", a.dataset.nav === name));
}

function empty(html) {
  return `<div class="empty">${html}</div>`;
}

// reasonText turns the lens's "hide (Price talk), spam" into "Price talk, spam".
function reasonText(r) {
  if (r === "the policy's rule") return "its policy's rule";
  return String(r).replace(/(^|, )(?:hide|spam|off-topic|sensitive) \(([^)]*)\)/g, "$1$2");
}

function title(text) {
  return esc((text || "").split("\n")[0] || "(untitled)");
}

// ---------- views ----------

async function viewHome() {
  setNav("home");
  const [home, gov] = await Promise.all([api("home"), api("gov").catch(() => [])]);
  const cards = home.active.map((c) => `
    <a class="card" href="${clubHash(c.id)}">
      <span class="go">${ICONS.arrow}</span>
      ${cardTitle(c)}
      <span class="tags">
        <span class="chip">${plural(c.threads, "thread", "threads")}</span>
        <span class="chip ${c.lenses > 1 ? "accent" : ""}">${plural(c.lenses, "lens", "lenses")}</span>
        <span class="chip">${esc(c.policy)}</span>
      </span>
    </a>`).join("");
  const forks = home.recentForks.length
    ? `<div class="list">${home.recentForks.map((id) => `
        <a class="row" href="${clubHash(id)}"><span class="main"><span class="t">${esc(id)}</span></span><span class="end">${ICONS.fork}</span></a>`).join("")}</div>`
    : empty("No forks yet. Open any club and fork its moderation.");
  const props = gov.slice(0, 5).map((p) => `
    <a class="row" href="${clubHash(p.club)}">
      <span class="num">#${esc(p.id)}</span>
      <span class="main"><span class="t">${esc(p.title)}</span></span>
      <span class="end">${p.threads > 0 ? `${ICONS.reply} ${esc(p.threads)}` : "Discuss"}</span>
    </a>`).join("");
  app.innerHTML = `
    <section class="hero">
      <div class="hero-copy">
        <span class="eyebrow"><b>LIVE</b> Forkable moderation on Gno.land</span>
        <h1>Fork the moderators.<br><span class="grad-text">Keep the conversation.</span></h1>
        <p class="lead">Every post lives permanently on chain. A club is just a lens over them, with its own moderators and rules written in readable Go.
        Disagree? Fork the club in one transaction and keep every post, every reply, every person.</p>
        <div class="actions">
          <a class="btn primary" href="#/new">${ICONS.plus} Start a club</a>
          <a class="btn ghost" href="#/gov">Debate a GovDAO proposal</a>
        </div>
        <div class="stats">
          <div class="stat"><b>${esc(home.posts)}</b><span>posts, never deleted</span></div>
          <div class="stat"><b>${home.active.length}</b><span>conversations</span></div>
          <div class="stat"><b>${home.recentForks.length}</b><span>forks</span></div>
        </div>
      </div>
      ${heroViz()}
    </section>
    <div class="steps">
      <div class="step"><span class="n">01</span><span class="ic">${ICONS.stack}</span><h3>Posts are permanent</h3><p>Everything lands in one shared commons on chain. Authors can retract. Nobody can delete.</p></div>
      <div class="step"><span class="n">02</span><span class="ic">${ICONS.eye}</span><h3>Clubs are lenses</h3><p>A club's moderators and policy decide what to show, never what exists. Every call is in a public log.</p></div>
      <div class="step"><span class="n">03</span><span class="ic">${ICONS.fork}</span><h3>Fork the rules</h3><p>One transaction gives you the same posts, past and future, under rules you choose.</p></div>
    </div>
    <h2>Active conversations</h2>
    ${cards ? `<div class="grid">${cards}</div>` : empty(`Nothing yet. <a href="#/new">Start the first club</a>.`)}
    <div class="cols">
      <section><h2>Recent forks</h2>${forks}</section>
      <section><h2>GovDAO proposals</h2>${props ? `<div class="list">${props}</div>` : empty("GovDAO is not available on this chain.")}</section>
    </div>`;
}

// heroViz illustrates the idea: one commons feeding three lenses that
// show the same post differently. It is a diagram, not live data.
function heroViz() {
  const dot = (g) => `<i style="background:${g}"></i>`;
  return `
    <div class="viz" aria-hidden="true">
      <svg class="wires" viewBox="0 0 100 92" preserveAspectRatio="none">
        <defs><linearGradient id="wireGrad" x1="0" x2="1"><stop offset="0" stop-color="#6f86ff"/><stop offset="1" stop-color="#a46bff"/></linearGradient></defs>
        <path class="wire" d="M38 46 C 46 46, 46 11, 54 11"/>
        <path class="wire" d="M38 46 L 54 44"/>
        <path class="wire" d="M38 46 C 46 46, 46 77, 54 77"/>
      </svg>
      <div class="node commons">
        <div class="lbl"><span>THE COMMONS</span><span>∞</span></div>
        <div class="p">${dot("linear-gradient(135deg,#ff9a76,#d4a017)")}Welcome, builders!</div>
        <div class="p">${dot("linear-gradient(135deg,#46e0a3,#13a26b)")}My chess realm…</div>
        <div class="p hot">${dot("linear-gradient(135deg,#ff9a76,#d4a017)")}GNOT price thread</div>
        <div class="p">${dot("linear-gradient(135deg,#6aa8ff,#5d74ff)")}Gas tip + link</div>
      </div>
      <div class="node lens-node l1"><h4>Original club <small>open</small></h4><div class="v hide">${ICONS.eyeOff} Price thread hidden</div></div>
      <div class="node lens-node l2"><h4>Fork: strict <small>no-links</small></h4><div class="v fold">${ICONS.fold} Link post folded</div></div>
      <div class="node lens-node l3"><h4>Fork: unfiltered <small>open</small></h4><div class="v show">${ICONS.eye} Everything shown</div></div>
    </div>`;
}

function cardTitle(c) {
  if (!c.anchor) return `<span class="kicker">Club</span><span class="title">${esc(c.name)}</span>`;
  if (/^gno\.land\/r\/gov\/dao:\d+$/.test(c.anchor)) return `<span class="kicker">GovDAO</span><span class="title">${esc(discussionName(c))}</span>`;
  return `<span class="kicker">Realm discussion</span><span class="title path" title="${esc(c.anchor)}">${esc(c.anchor.replace(/^gno\.land/, ""))}</span>`;
}

function discussionName(c) {
  const m = /^gno\.land\/r\/gov\/dao:(\d+)$/.exec(c.anchor || "");
  return m ? `GovDAO proposal #${m[1]}` : `Discussion: ${c.anchor}`;
}

function lensTabs(lenses, currentId, threadId) {
  return `<div class="lenses" role="tablist" aria-label="Lenses on this conversation">${lenses.map((l) => {
    const href = threadId ? `${clubHash(l.id)}/t/${threadId}` : clubHash(l.id);
    const name = l.anchor && !l.parent ? "Open root" : l.name;
    const on = l.id === currentId;
    return `<a role="tab" aria-selected="${on}" class="lens ${on ? "on" : ""}" href="${href}">${esc(name)}<small>${esc(l.policy)}</small></a>`;
  }).join("")}</div>`;
}

function clubHeader(c, lenses, threadId) {
  const isMod = account && c.mods.includes(account.address);
  const heading = c.anchor && !c.parent ? discussionName(c) : c.name;
  const parentName = c.parent && (c.parent.startsWith("anchor:") ? "the open root" : c.parent);
  const mods = c.mods.length
    ? c.mods.map((m) => `${avatar(m, "sm")}<span class="mono">${esc(short(m))}</span>`).join(" ")
    : "none, anyone can post";
  const gnoweb = realmURL(CFG.lens) + ":" + (c.anchor && !c.parent ? "a?anchor=" + encodeURIComponent(c.anchor) : "c/" + c.id);
  return `
    <div class="crumbs"><a href="#/">Clubs</a><span>/</span>${c.parent ? `<a href="${clubHash(c.parent)}">${esc(parentName)}</a><span>/</span>` : ""}<span>${esc(heading)}</span></div>
    <div class="club-head">
      <h1>${esc(heading)}</h1>
      <div class="actions">
        <button class="btn primary" data-act="compose">${ICONS.plus} New thread</button>
        <button class="btn ghost" data-act="fork">${ICONS.fork} Fork</button>
        ${isMod ? `<button class="btn ghost" data-act="policy">Policy</button>` : ""}
      </div>
    </div>
    <div class="facts">
      <span>Policy <span class="chip ${c.policyBuiltin ? "" : "amber"}">${esc(c.policy)}${c.policyBuiltin ? "" : " · unverified"}</span></span>
      <span>Moderators ${mods}</span>
      ${c.parent ? `<span>${ICONS.fork.replace("<svg", '<svg width="14" height="14"')} Forked from <a href="${clubHash(c.parent)}">${esc(parentName)}</a></span>` : ""}
      <span>${gnowebLink(gnoweb, "View on gnoweb ↗")}</span>
    </div>
    ${lenses.length > 1 ? `<div class="lens-bar"><p>${lenses.length} lenses on this conversation. Same posts, different rules.</p>${lensTabs(lenses, c.id, threadId)}</div>` : ""}`;
}

async function viewClub(clubId, before) {
  setNav("");
  const [c, lenses, threads] = await Promise.all([
    api(`club?club=${encodeURIComponent(clubId)}`),
    api(`lenses?club=${encodeURIComponent(clubId)}`),
    api(`threads?club=${encodeURIComponent(clubId)}&before=${before || 0}&n=20`),
  ]);
  const rows = threads.map((t) => `
    <a class="row ${t.verdict === "collapse" ? "dim" : ""}" href="${clubHash(c.id)}/t/${t.id}">
      ${avatar(t.author)}
      <span class="main">
        <span class="t">${title(t.excerpt)}</span>
        <span class="sub">${t.pinned ? `<span class="chip accent">${ICONS.pin} Pinned</span>` : ""}${t.verdict === "collapse" ? `<span class="chip amber">Folded</span>` : ""}<span>${who(t)}</span><span>· block ${esc(t.height)}</span></span>
      </span>
      <span class="end">${ICONS.reply} ${esc(t.threadSize)}</span>
    </a>`).join("");
  const last = threads.length ? threads[threads.length - 1].id : "";
  app.innerHTML = clubHeader(c, lenses) + `
    <h2>Threads</h2>
    ${rows ? `<div class="list">${rows}</div>` : empty("No threads yet. Start the first one.")}
    ${threads.length === 20 ? `<p><a class="btn ghost sm" href="${clubHash(c.id)}?before=${last}">Older threads</a></p>` : ""}`;
  bindClubActions(c);
}

// decodeBody reads a percent-encoded body from the JSON API.
function decodeBody(p) {
  try {
    return decodeURIComponent(p.bodyPct || "");
  } catch (e) {
    return p.excerpt || "";
  }
}

async function viewThread(clubId, rootId) {
  setNav("");
  const [c, lenses, first] = await Promise.all([
    api(`club?club=${encodeURIComponent(clubId)}`),
    api(`lenses?club=${encodeURIComponent(clubId)}`),
    api(`thread?club=${encodeURIComponent(clubId)}&post=${rootId}&n=10`),
  ]);
  if (!first.posts.length) {
    app.innerHTML = clubHeader(c, lenses) + empty("This thread is not part of this conversation.");
    bindClubActions(c);
    return;
  }
  const isMod = account && c.mods.includes(account.address);
  const lensName = (id) => (lenses.find((l) => l.id === id) || { name: id }).name;
  const renderPost = (p) => {
    const elsewhere = p.shownIn.length
      ? `<p class="elsewhere">${ICONS.eye}<span>Shown in ${p.shownIn.map((id) => `<a href="${clubHash(id)}/t/${rootId}">${esc(lensName(id))}</a>`).join(", ")}</span></p>` : "";
    let body = `<div class="body">${md(decodeBody(p))}</div>`;
    if (p.verdict === "hide" || p.verdict === "collapse") {
      const hide = p.verdict === "hide";
      body = `<details class="reveal"><summary class="verdict ${p.verdict}">${hide ? ICONS.eyeOff : ICONS.fold}
          <span class="grow"><b>${hide ? "Hidden" : "Folded"} by this lens</b>${p.reasons ? ` · ${esc(reasonText(p.reasons))}` : ""}</span><span class="show">Show</span></summary>${body}</details>${elsewhere}`;
    }
    const mine = account && account.address === p.author;
    const isRoot = String(p.id) === String(rootId);
    return `
      <article class="post ${isRoot ? "root" : "reply"} ${p.verdict === "hide" ? "hidden-post" : ""}" style="--depth:${Math.min(p.depth, 6)}" id="p${p.id}">
        <header>${avatar(p.author)}<span class="who">${who(p)}</span><span class="dot"></span><span>block ${esc(p.height)}</span>
          <span class="dot"></span><span class="mono">#${esc(p.id)}</span>
          ${p.parent !== "0" && p.parent !== rootId ? `<span class="dot"></span><a href="#p${esc(p.parent)}">reply to #${esc(p.parent)}</a>` : ""}
          ${p.retracted ? `<span class="chip red">Retracted</span>` : ""}${p.pinned ? `<span class="chip accent">${ICONS.pin} Pinned</span>` : ""}</header>
        ${body}
        <footer>
          <button class="link" data-reply="${p.id}">${ICONS.reply} Reply</button>
          ${isMod ? `<button class="link" data-label="${p.id}">${ICONS.tag} Label</button>` : ""}
          ${mine && !p.retracted ? `<button class="link" data-retract="${p.id}">${ICONS.undo} Retract</button>` : ""}
        </footer>
      </article>`;
  };
  const bindPosts = (root) => {
    root.querySelectorAll("[data-reply]").forEach((b) => (b.onclick = () => compose(c.id, b.dataset.reply)));
    root.querySelectorAll("[data-label]").forEach((b) => (b.onclick = () => label(c.id, b.dataset.label)));
    root.querySelectorAll("[data-retract]").forEach((b) => (b.onclick = () =>
      confirm("Retract this post? It stays in the commons, marked as retracted.") &&
      act("Retract", () => call(CFG.commons, "Retract", [b.dataset.retract]))));
  };

  app.innerHTML = clubHeader(c, lenses, rootId) +
    `<div class="thread-head"><a href="${clubHash(c.id)}">${ICONS.back} All threads</a></div>
     <div class="thread" id="thread">${first.posts.map(renderPost).join("")}</div>
     <p><button class="btn ghost sm" id="more" ${first.next === "0" ? "hidden" : ""}>Load more replies</button></p>`;
  bindClubActions(c);
  const thread = document.getElementById("thread");
  bindPosts(thread);

  let next = first.next;
  const more = document.getElementById("more");
  more.onclick = async () => {
    more.disabled = true;
    try {
      const page = await api(`thread?club=${encodeURIComponent(c.id)}&post=${rootId}&after=${next}&n=10`);
      const holder = document.createElement("div");
      holder.innerHTML = page.posts.map(renderPost).join("");
      bindPosts(holder);
      while (holder.firstElementChild) thread.appendChild(holder.firstElementChild);
      next = page.next;
      more.hidden = next === "0";
    } catch (e) {
      notify(`Could not load more replies: ${e.message}`, true);
    } finally {
      more.disabled = false;
    }
  };
}

function bindClubActions(c) {
  const on = (name, fn) => { const el = app.querySelector(`[data-act="${name}"]`); if (el) el.onclick = fn; };
  on("compose", () => compose(c.id, 0));
  on("fork", () => fork(c.id));
  on("policy", () => setPolicy(c.id, c.policy));
}

async function viewGov() {
  setNav("gov");
  const gov = await api("gov");
  app.innerHTML = `<div class="page-head"><h1>GovDAO proposals</h1>
    <p>Every GovDAO proposal can have a permanent discussion, tied to its path on chain. Fork it to moderate your own view.</p></div>
    ${gov.length ? `<div class="list">${gov.map((p) => `
      <a class="row" href="${clubHash(p.club)}">
        <span class="num">#${esc(p.id)}</span>
        <span class="main"><span class="t">${esc(p.title)}</span></span>
        <span class="end">${p.threads > 0 ? `${ICONS.reply} ${esc(p.threads)}` : "Discuss"}</span>
      </a>`).join("")}</div>`
      : empty("GovDAO is not available on this chain.")}`;
}

async function viewNew() {
  setNav("new");
  app.innerHTML = `<div class="page-head"><h1>Start a club</h1>
    <p>A new club starts its own conversation, and you become its first moderator.</p></div>
    <div class="panel">
      <ol>
        <li>Pick a short ID and a name.</li>
        <li>Choose a policy: <code>open</code>, <code>named</code>, <code>min-age</code> and more, each a readable Go function.</li>
        <li>Approve one transaction in Adena.</li>
      </ol>
      <p class="muted small">Want to moderate an existing conversation differently? Fork its club instead; you keep every post.</p>
      <button class="btn primary" id="go-new">${ICONS.plus} Start a club</button>
    </div>`;
  document.getElementById("go-new").onclick = newClub;
}

// ---------- router ----------

async function route() {
  const [path, query] = location.hash.replace(/^#/, "").split("?");
  const parts = (path || "/").split("/").filter(Boolean).map(decodeURIComponent);
  const params = new URLSearchParams(query || "");
  try {
    if (parts[0] === "c" && parts[2] === "t") await viewThread(parts[1], parts[3]);
    else if (parts[0] === "c") await viewClub(parts[1], params.get("before"));
    else if (parts[0] === "gov") await viewGov();
    else if (parts[0] === "new") await viewNew();
    else await viewHome();
  } catch (e) {
    app.innerHTML = `<div class="page-head"><h1>Something went wrong</h1><p class="error-text">${esc(e.message)}</p></div>
      <p class="muted small mono">Reading from ${esc(CFG.rpc)} (${esc(CFG.chainId)}), lens ${esc(CFG.lens)}.</p>`;
  }
  window.scrollTo(0, 0);
}

document.getElementById("connect").onclick = connect;
document.getElementById("chain").textContent = CFG.lens;
document.getElementById("net").textContent = CFG.network || CFG.chainId;
window.addEventListener("hashchange", route);
route();
