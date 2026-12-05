// Builds the café menu: filter chips, a photo grid, and a detail sheet (<dialog>) per item.
// Smoothness: filtering only toggles the `hidden` attribute; the sheet slides with transform.
// There is no scroll listener at all.
import { CONFIG as C } from "./config.js";

const ESC = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
const esc = (s = "") => String(s).replace(/[&<>"']/g, (c) => ESC[c]);
const nf = new Intl.NumberFormat("en-US");
const price = (n) => (typeof n === "number" ? `${esc(C.currency)}${nf.format(n)}` : esc(n));

document.title = `${C.name} · Menu`;

const items = C.sections.flatMap((s, si) => s.items.map((it, ii) => ({ ...it, id: `${si}-${ii}` })));
const byId = new Map(items.map((it) => [it.id, it]));
const filters = [...new Set(items.flatMap((it) => it.filters || []))];

const visual = (it, cls) => it.photo
  ? `<div class="${cls}"><img src="${esc(it.photo)}" alt="${esc(it.name)}" loading="lazy" decoding="async" width="600" height="600"></div>`
  : `<div class="${cls} tile" data-tint="${esc(it.tint || "#E7E1D4")}" aria-hidden="true"><span>${esc(it.name[0])}</span></div>`;
// The CSP blocks inline style="" attributes, so tints are applied through the CSSOM instead
const paintTiles = (root) => root.querySelectorAll("[data-tint]").forEach((el) => el.style.setProperty("--tint", el.dataset.tint));

document.getElementById("app").innerHTML = `
  <header class="hero">
    <p class="eyebrow">${esc(C.tagline)}</p>
    <h1>${esc(C.name)}</h1>
    <p class="hours">${esc(C.hours)}</p>
  </header>

  <div class="chips" role="toolbar" aria-label="Filter">
    <button class="chip on" data-filter="">All</button>
    ${filters.map((f) => `<button class="chip" data-filter="${esc(f)}">${esc(f)}</button>`).join("")}
  </div>

  ${C.sections.map((s, si) => `
  <section class="sec" data-sec>
    <h2>${esc(s.title)}</h2>
    <div class="grid">
      ${s.items.map((it, ii) => {
        const item = byId.get(`${si}-${ii}`);
        return `
        <button class="item" data-id="${item.id}" data-filters="${esc((it.filters || []).join(" "))}">
          ${visual(it, "pic")}
          <span class="name">${esc(it.name)}</span>
          <span class="short">${esc(it.short || "")}</span>
          <span class="price">${price(it.price)}</span>
        </button>`;
      }).join("")}
    </div>
  </section>`).join("")}

  <footer class="foot">${esc(C.note)}</footer>`;
paintTiles(document.getElementById("app"));

// ---------- Filters ----------
const chips = document.querySelectorAll(".chip");
document.querySelector(".chips").addEventListener("click", (e) => {
  const chip = e.target.closest(".chip");
  if (!chip) return;
  const f = chip.dataset.filter;
  chips.forEach((c) => c.classList.toggle("on", c === chip));
  document.querySelectorAll(".item").forEach((el) => {
    el.hidden = !!f && !el.dataset.filters.split(" ").includes(f);
  });
  document.querySelectorAll("[data-sec]").forEach((sec) => {
    sec.hidden = !sec.querySelector(".item:not([hidden])");
  });
});

// ---------- Detail sheet ----------
const sheet = document.getElementById("sheet");
document.getElementById("app").addEventListener("click", (e) => {
  const btn = e.target.closest(".item");
  if (!btn) return;
  const it = byId.get(btn.dataset.id);
  sheet.innerHTML = `
    <div class="sheet-body">
      <button class="close" aria-label="Close">×</button>
      ${visual(it, "hero-pic")}
      <div class="sheet-text">
        <div class="row"><h3>${esc(it.name)}</h3><span class="price">${price(it.price)}</span></div>
        <p>${esc(it.desc || it.short || "")}</p>
        ${(it.filters || []).length ? `<div class="tags">${it.filters.map((f) => `<span>${esc(f)}</span>`).join("")}</div>` : ""}
        ${it.allergens ? `<p class="allergens"><b>Allergens</b> ${esc(it.allergens)}</p>` : ""}
      </div>
    </div>`;
  paintTiles(sheet);
  sheet.showModal();
});
// Close on the × button or a tap on the dimmed backdrop
sheet.addEventListener("click", (e) => {
  if (e.target === sheet || e.target.closest(".close")) sheet.close();
});
