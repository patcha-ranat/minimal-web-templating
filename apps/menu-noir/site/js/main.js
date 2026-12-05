// Builds the bar menu: sticky category tabs + swipeable rows of drink cards.
// Smoothness: swiping uses native CSS scroll-snap (compositor, no JS per frame).
// The active tab is tracked with IntersectionObserver (fires a few times, not every frame).
import { CONFIG as C } from "./config.js";

const ESC = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
const esc = (s = "") => String(s).replace(/[&<>"']/g, (c) => ESC[c]);
const nf = new Intl.NumberFormat("en-US");
const price = (n) => (typeof n === "number" ? `${esc(C.currency)}${nf.format(n)}` : esc(n));
const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, "-");

// Thin brass line drawings, used when a drink has no photo yet
const GLASSES = {
  coupe: "M22 34 Q50 62 78 34 Z M50 48 V84 M36 86 H64",
  rocks: "M28 40 H72 L68 84 H32 Z M33 62 H67",
  highball: "M34 22 H66 L63 88 H37 Z M36 40 H64",
  wine: "M34 22 H66 Q68 56 50 60 Q32 56 34 22 Z M50 60 V86 M38 88 H62",
  flute: "M42 16 H58 Q60 50 50 60 Q40 50 42 16 Z M50 60 V86 M40 88 H60",
};
const glass = (g = "coupe") =>
  `<svg class="glass" viewBox="0 0 100 100" aria-hidden="true"><path d="${GLASSES[g] || GLASSES.coupe}"/></svg>`;

document.title = `${C.name} · Menu`;
const brand = document.getElementById("brand");
brand.textContent = C.name;

document.getElementById("tabs").innerHTML = C.categories
  .map((c) => `<a href="#${slug(c.title)}" data-tab="${slug(c.title)}">${esc(c.title)}</a>`).join("");

document.getElementById("app").innerHTML = `
  <section class="hero">
    <p class="eyebrow">${esc(C.tagline)}</p>
    <h1>${esc(C.name)}</h1>
    <div class="line"></div>
  </section>
  ${C.categories.map((cat) => `
  <section class="cat" id="${slug(cat.title)}">
    <div class="cat-head"><h2>${esc(cat.title)}</h2><span>${esc(cat.note || "")}</span></div>
    <div class="rail" tabindex="0" aria-label="${esc(cat.title)}">
      ${cat.items.map((it) => `
      <article class="card">
        <div class="media">${it.photo
          ? `<img src="${esc(it.photo)}" alt="${esc(it.name)}" loading="lazy" decoding="async" width="720" height="900">`
          : glass(it.glass)}</div>
        <div class="info">
          <h3>${esc(it.name)}</h3>
          <p>${esc(it.notes)}</p>
          <span class="price">${price(it.price)}</span>
        </div>
      </article>`).join("")}
    </div>
  </section>`).join("")}
  <footer class="foot">${esc(C.footer)}</footer>`;

// Highlight the tab of the category in view, and keep that tab visible in the tab bar
const tabs = new Map([...document.querySelectorAll("[data-tab]")].map((a) => [a.dataset.tab, a]));
let active = null;
const io = new IntersectionObserver((entries) => {
  for (const e of entries) {
    if (!e.isIntersecting) continue;
    const tab = tabs.get(e.target.id);
    if (tab === active) continue;
    active?.classList.remove("on");
    tab.classList.add("on");
    tab.scrollIntoView({ inline: "center", block: "nearest", behavior: "smooth" });
    active = tab;
  }
}, { rootMargin: "-45% 0px -50% 0px" });
document.querySelectorAll(".cat").forEach((s) => io.observe(s));

// Cards fade in once
const reveal = new IntersectionObserver((entries) => {
  for (const e of entries) if (e.isIntersecting) { e.target.classList.add("in"); reveal.unobserve(e.target); }
}, { threshold: 0.2 });
document.querySelectorAll(".card, .cat-head").forEach((el) => reveal.observe(el));
