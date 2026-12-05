// Entry point: builds the book, the page indicator and the visit section.
import { CONFIG } from "./config.js";
import { createBook } from "./book.js";
import { esc } from "./pages.js";

const $ = (id) => document.getElementById(id);
const { restaurant, footer } = CONFIG;

document.title = `${restaurant.name} · Menu`;
$("brand").textContent = restaurant.name;

const hint = $("hint"), count = $("count"), where = $("where");
const pad = (n) => String(n).padStart(2, "0");

const book = createBook({
  stage: $("stage"),
  book: $("book"),
  scroller: $("scroller"),
  config: CONFIG,
  onChange({ state, last, folios, total, label }) {
    // Text only changes when a page settles, never per frame
    hint.classList.toggle("gone", state > 0);
    where.textContent = label;
    count.textContent = folios.length
      ? `${folios.map(pad).join("–")} / ${pad(total)}`
      : state === 0 ? "Menu" : "Fin";
    $("prev").disabled = state === 0;
    $("next").disabled = state === last;
  },
});

$("prev").addEventListener("click", book.prev);
$("next").addEventListener("click", book.next);
window.addEventListener("keydown", (e) => {
  if (e.key === "ArrowRight") { e.preventDefault(); book.next(); }
  if (e.key === "ArrowLeft") { e.preventDefault(); book.prev(); }
});

const tel = footer.phone ? footer.phone.replace(/[^+\d]/g, "") : "";
$("visit").innerHTML = `
  <div class="monogram-ring">${esc(restaurant.monogram)}</div>
  <h2>${esc(restaurant.name)}</h2>
  <p>${esc(footer.address)}</p>
  <p>${esc(footer.hours)}</p>
  <div class="actions">
    ${footer.reserveUrl ? `<a class="btn solid" href="${esc(footer.reserveUrl)}" target="_blank" rel="noopener">Reserve a table</a>` : ""}
    ${tel ? `<a class="btn" href="tel:${esc(tel)}">Call ${esc(footer.phone)}</a>` : ""}
  </div>`;
