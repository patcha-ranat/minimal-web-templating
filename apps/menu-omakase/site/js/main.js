// Builds the course-by-course tasting menu.
// Smoothness: the browser's own scroll-snap moves between courses (no JS while scrolling).
// Courses fade in once via IntersectionObserver (a class toggle → CSS transition on transform/opacity).
import { CONFIG as C } from "./config.js";

const ESC = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
const esc = (s = "") => String(s).replace(/[&<>"']/g, (c) => ESC[c]);
const pad = (n) => String(n).padStart(2, "0");

document.title = `${C.name} · Omakase`;

const photo = (c) => c.photo
  ? `<img src="${esc(c.photo)}" alt="${esc(c.name)}" loading="lazy" decoding="async" width="800" height="800">`
  : `<svg viewBox="0 0 100 100" aria-hidden="true"><path class="enso" d="M50 12 C78 12 90 32 88 54 C86 76 66 90 46 88 C24 86 11 68 13 47 C15 30 24 21 36 16"/></svg>`;

const total = C.courses.length;
document.getElementById("app").innerHTML = `
  <section class="scene hero">
    <div class="seal" aria-hidden="true">${esc(C.seal)}</div>
    <h1>${esc(C.name)}</h1>
    <p class="sub">${esc(C.subtitle)}</p>
    <p class="intro" data-reveal>${esc(C.intro)}</p>
    <p class="meta" data-reveal>${total} courses · ${esc(C.price)}</p>
    <p class="cue">scroll</p>
  </section>

  ${C.courses.map((c, i) => `
  <section class="scene course" data-reveal>
    <div class="num"><span>${pad(i + 1)}</span><small>/ ${pad(total)}</small></div>
    <figure class="dish">${photo(c)}</figure>
    <div class="text">
      <p class="jp" lang="ja">${esc(c.jp)}</p>
      <h2>${esc(c.name)}</h2>
      <p class="desc">${esc(c.desc)}</p>
    </div>
  </section>`).join("")}

  <section class="scene pairing" data-reveal>
    <p class="label">Optional</p>
    <h2>${esc(C.pairing.title)}</h2>
    <ul>${C.pairing.lines.map((l) => `<li>${esc(l)}</li>`).join("")}</ul>
    <p class="meta">${esc(C.pairing.price)}</p>
  </section>

  <section class="scene closing" data-reveal>
    <div class="seal small" aria-hidden="true">${esc(C.seal)}</div>
    <h2>${esc(C.closing.title)}</h2>
    <p>${esc(C.closing.text)}</p>
    <p class="note">${esc(C.closing.note)}</p>
  </section>`;

const io = new IntersectionObserver((entries) => {
  for (const e of entries) if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); }
}, { threshold: 0.35 });
document.querySelectorAll("[data-reveal]").forEach((el) => io.observe(el));
