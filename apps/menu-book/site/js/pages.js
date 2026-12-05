// Turns the pages in config.js into HTML for one side of a leaf.
// Pure functions, no DOM work: book.js decides where each page goes.

const ESC = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
export const esc = (s = "") => String(s).replace(/[&<>"']/g, (c) => ESC[c]);

const TAGS = { v: "V", gf: "GF", signature: "✦", spicy: "♨" };
const TAG_TITLES = { v: "Vegetarian", gf: "Gluten-free", signature: "Signature", spicy: "Spicy" };

export function priceFormatter({ symbol = "", position = "before" } = {}) {
  const nf = new Intl.NumberFormat("en-US");
  return (n) => {
    if (n === undefined || n === null || n === "") return "";
    const v = typeof n === "number" ? nf.format(n) : esc(n);
    return position === "after" ? `${v} ${esc(symbol)}` : `${esc(symbol)}${v}`;
  };
}

const tags = (list = []) =>
  list.filter((t) => TAGS[t])
    .map((t) => `<abbr class="tag" title="${TAG_TITLES[t]}">${TAGS[t]}</abbr>`).join("");

// A photo, or an empty porcelain plate when there is none.
// width/height stop the layout jumping while the image loads; lazy keeps far pages from downloading early.
function photo(src, alt, cls) {
  if (!src) return `<div class="${cls} plate" aria-hidden="true"><span></span></div>`;
  return `<div class="${cls}"><img src="${esc(src)}" alt="${esc(alt)}" loading="lazy" decoding="async" width="800" height="1000"></div>`;
}

const folio = (n) => (n ? `<footer class="folio">${n}</footer>` : "");

const renderers = {
  cover: (_, { restaurant }) => `
    <div class="cover">
      <div class="foil-frame">
        <div class="monogram">${esc(restaurant.monogram)}</div>
        <h1 class="foil">${esc(restaurant.name)}</h1>
        <div class="rule"></div>
        <p class="cover-sub">${esc(restaurant.tagline)}</p>
        <p class="cover-est">${esc(restaurant.established)}</p>
      </div>
    </div>`,

  back: (_, { restaurant }) => `
    <div class="cover rear">
      <div class="foil-frame">
        <div class="monogram small">${esc(restaurant.monogram)}</div>
        <p class="cover-est">Merci</p>
      </div>
    </div>`,

  endpaper: () => `<div class="endpaper"></div>`,

  paper: (_, { restaurant }) => `<div class="paper-back"><span>${esc(restaurant.monogram)}</span></div>`,

  blank: (_, __, n) => `<div class="page blank"><div class="flourish">❦</div>${folio(n)}</div>`,

  intro: (p, _, n) => `
    <div class="page intro">
      <p class="kicker">${esc(p.kicker)}</p>
      <h2>${esc(p.title)}</h2>
      <div class="rule"></div>
      <p class="lede">${esc(p.text)}</p>
      ${p.signature ? `<p class="signature">${esc(p.signature)}</p>` : ""}
      ${folio(n)}
    </div>`,

  list: (p, { price }, n) => `
    <div class="page list">
      <header>
        <p class="kicker">${esc(p.kicker)}</p>
        <h2>${esc(p.title)}</h2>
        ${p.note ? `<p class="note">${esc(p.note)}</p>` : ""}
      </header>
      <ul class="dishes">
        ${(p.items || []).map((it) => `
          <li class="dish${it.photo ? " has-photo" : ""}">
            ${it.photo ? photo(it.photo, it.name, "thumb") : ""}
            <div class="dish-text">
              <div class="dish-line"><h3>${esc(it.name)}${tags(it.tags)}</h3><span class="dots"></span><span class="price">${price(it.price)}</span></div>
              ${it.desc ? `<p class="desc">${esc(it.desc)}</p>` : ""}
            </div>
          </li>`).join("")}
      </ul>
      ${folio(n)}
    </div>`,

  feature: (p, { price }, n) => {
    const it = p.item || {};
    return `
    <div class="page feature">
      <p class="kicker">${esc(p.kicker)}</p>
      ${photo(it.photo, it.name, "arch")}
      <h2>${esc(it.name)}${tags(it.tags)}</h2>
      <p class="desc">${esc(it.desc)}</p>
      <p class="price big">${price(it.price)}</p>
      ${folio(n)}
    </div>`;
  },

  notes: (p, _, n) => `
    <div class="page notes">
      <h2>${esc(p.title)}</h2>
      <div class="rule"></div>
      ${(p.lines || []).map((l) => `<p>${esc(l)}</p>`).join("")}
      <div class="flourish">❦</div>
      ${folio(n)}
    </div>`,
};

export function renderPage(page, ctx) {
  const fn = renderers[page.kind] || renderers.blank;
  return fn(page, ctx, page.folio);
}

// Short label for the page indicator ("To Begin", "Signature", ...)
export const pageLabel = (p) =>
  p.kind === "feature" ? p.kicker || p.item?.name : p.title || p.kicker || "";
