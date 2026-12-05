// The scroll-driven book.
//
// How it stays smooth on phones (60–120 fps):
//  • A tall "scroller" section gives the page its scroll length; the book sits in a sticky stage.
//  • Per frame we only write `transform` / `opacity` (GPU-composited, no layout, no repaint),
//    and only on elements whose value actually changed.
//  • Only the 3 leaves around the current page are visible and promoted to GPU layers;
//    the rest are `visibility: hidden`, so the GPU composites ~6 textures, not the whole book.
//  • Nothing is written to <html>/<body> styles while scrolling (that restyles the entire page).
//  • The animation loop only runs while the book is moving, then sleeps.
//  • Height-only resizes (the phone's address bar showing/hiding) are ignored.
import { renderPage, pageLabel, priceFormatter } from "./pages.js";

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const easeInOut = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);
// Part of each page-turn's scroll distance where the page rests flat (start and end),
// so a page can be read without having to stop the scroll at an exact spot.
const REST = 0.12;
const PAGE_RATIO = 0.7; // width / height, close to A5 (side-by-side pages)
const PHONE_RATIO = 0.64; // a little taller on phones, to use the screen

export function createBook({ stage, book, scroller, config, onChange }) {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const ctx = { restaurant: config.restaurant, price: priceFormatter(config.currency) };
  const content = config.pages.map((p, i) => ({ ...p, folio: i + 1 }));

  const S = { mode: "", vw: 0, vh: 0, pw: 0, step: 1, top: 0, flips: 0, leaves: [], states: [], shift: NaN, state: -1 };
  let target = 0, current = 0, raf = 0, lastTime = 0;

  // ---------- Which page goes on which side of which leaf ----------
  function plan(mode) {
    const cover = { kind: "cover" }, back = { kind: "back" }, end = { kind: "endpaper" }, paper = { kind: "paper" };
    if (mode === "spread") {
      // Two pages side by side. Leaf k = [front: P[2k] on the right, back: P[2k+1] on the left after turning].
      const pages = content.length % 2 ? [...content, { kind: "blank", folio: content.length + 1 }] : content;
      const P = [cover, end, ...pages, end, back];
      const leaves = [];
      for (let k = 0; k < P.length; k += 2) leaves.push([P[k], P[k + 1]]);
      // state k (after k turns): left = P[2k-1], right = P[2k]
      const states = Array.from({ length: leaves.length + 1 }, (_, k) =>
        [P[2 * k - 1], P[2 * k]].filter((p) => p && p.folio));
      return { leaves, flips: leaves.length, states };
    }
    // One page at a time (phones): each page turns over to the left like a notebook.
    const leaves = [[cover, end], ...content.map((p) => [p, paper]), [back, paper]];
    const states = leaves.map(([front]) => (front.folio ? [front] : []));
    return { leaves, flips: leaves.length - 1, states }; // the back cover stays put
  }

  function build(mode) {
    const { leaves, flips, states } = plan(mode);
    book.className = `book ${mode}`;
    book.replaceChildren();
    S.leaves = leaves.map(([front, backPage], i) => {
      const el = document.createElement("div");
      el.className = "leaf";
      el.innerHTML =
        `<div class="face front k-${front.kind}">${renderPage(front, ctx)}<i class="shade"></i></div>` +
        `<div class="face back k-${backPage.kind}">${renderPage(backPage, ctx)}<i class="shade"></i></div>`;
      book.appendChild(el);
      return { el, shades: el.querySelectorAll(".shade"), a: NaN, s: NaN, z: NaN, live: null, i };
    });
    S.flips = flips;
    S.states = states;
    S.mode = mode;
    S.state = -1;
    S.shift = NaN;
  }

  // ---------- Size & scroll length (only on real resizes) ----------
  function layout(force = false) {
    const vw = document.documentElement.clientWidth;
    const vh = window.innerHeight;
    if (!force && vw === S.vw && Math.abs(vh - S.vh) < 160) return; // address bar moved: ignore
    S.vw = vw;
    S.vh = vh;

    const mode = vw >= 760 && vw > vh * 1.1 ? "spread" : "single";
    const ratio = mode === "spread" ? PAGE_RATIO : PHONE_RATIO;
    const ph = mode === "spread"
      ? Math.min(vh * 0.8, (vw * 0.9) / 2 / ratio)
      : Math.min((vw * 0.84) / ratio, vh * 0.72);
    S.pw = Math.round(ph * ratio);

    const progress = S.flips ? current / S.flips : 0;
    if (mode !== S.mode) build(mode);

    book.style.setProperty("--pw", `${S.pw}px`);
    book.style.setProperty("--ph", `${Math.round(ph)}px`);
    book.style.perspective = `${Math.round(S.pw * 4)}px`; // on the book (not the stage) so leaves keep their z-index order

    S.step = Math.round(vh * (mode === "spread" ? 0.75 : 0.8)); // scroll distance per page turn
    scroller.style.height = `${S.flips * S.step + vh}px`;
    S.top = scroller.getBoundingClientRect().top + window.scrollY;

    // Snap points: each resting page is a gentle "stop" for touch scrolling
    scroller.querySelectorAll(".snap").forEach((n) => n.remove());
    for (let k = 0; k <= S.flips; k++) {
      const m = document.createElement("i");
      m.className = "snap";
      m.style.top = `${k * S.step}px`;
      scroller.appendChild(m);
    }

    target = readTarget();
    current = force ? target : clamp(progress * S.flips, 0, S.flips);
    render(current);
  }

  // ---------- Per-frame drawing: transforms and opacity only ----------
  function render(f) {
    const n = S.leaves.length;
    const cur = Math.floor(clamp(f, 0, S.flips));
    let u0 = 0, uLast = 0;

    for (const L of S.leaves) {
      const t = L.i < S.flips ? clamp(f - L.i, 0, 1) : 0;
      const u = reduced ? (t > 0.5 ? 1 : 0) : easeInOut(clamp((t - REST) / (1 - 2 * REST), 0, 1));
      if (L.i === 0) u0 = u;
      if (L.i === S.flips - 1) uLast = u;

      const a = Math.round(u * -18000) / 100; // 0 → -180deg, 0.01deg precision
      if (a !== L.a) {
        L.el.style.transform = `rotateY(${a}deg)`;
        L.a = a;
      }
      // Darken the turning page a little near 90°, like real paper catching less light
      const s = Math.round(Math.sin(u * Math.PI) * 40) / 100;
      if (s !== L.s) {
        L.shades[0].style.opacity = s;
        L.shades[1].style.opacity = s;
        L.s = s;
      }
      const z = u > 0 && u < 1 ? n + 1 : u >= 1 ? L.i + 1 : n - L.i;
      if (z !== L.z) {
        L.el.style.zIndex = z;
        L.z = z;
      }
      const live = L.i >= cur - 1 && L.i <= cur + 1;
      if (live !== L.live) {
        L.el.classList.toggle("live", live);
        L.live = live;
      }
    }

    // Spread mode: a closed book is centred on its cover, an open one on its spine.
    if (S.mode === "spread") {
      const shift = Math.round((-0.5 + 0.5 * u0 + 0.5 * uLast) * S.pw * 10) / 10;
      if (shift !== S.shift) {
        book.style.transform = `translate3d(${shift}px,0,0)`;
        S.shift = shift;
      }
    } else if (S.shift !== 0) {
      book.style.transform = "none";
      S.shift = 0;
    }

    const state = Math.round(clamp(f, 0, S.flips));
    if (state !== S.state) {
      S.state = state;
      const pages = S.states[state] || [];
      onChange?.({
        state,
        last: S.flips,
        folios: pages.map((p) => p.folio),
        total: content.length,
        label: pages.map(pageLabel).filter(Boolean).join(" · "),
      });
    }
  }

  // ---------- Scroll → smooth progress ----------
  const readTarget = () => clamp((window.scrollY - S.top) / S.step, 0, S.flips);

  function tick(now) {
    const dt = Math.min(64, now - (lastTime || now));
    lastTime = now;
    // Frame-rate independent easing toward the scroll position (same feel at 60 or 120 Hz)
    const k = 1 - Math.pow(1 - 0.28, dt / 16.67);
    current += (target - current) * k;
    if (Math.abs(target - current) < 0.0005) current = target;
    render(current);
    raf = current === target ? 0 : requestAnimationFrame(tick);
    if (!raf) lastTime = 0;
  }

  function onScroll() {
    target = readTarget();
    if (reduced) { current = target; render(current); return; }
    if (!raf) raf = requestAnimationFrame(tick);
  }

  function goTo(state) {
    const k = clamp(state, 0, S.flips);
    window.scrollTo({ top: S.top + k * S.step, behavior: reduced ? "auto" : "smooth" });
  }

  layout(true);
  window.addEventListener("scroll", onScroll, { passive: true });
  window.addEventListener("resize", () => layout(false), { passive: true });
  // Web fonts change nothing in the scroll math, but images above could: re-measure once loaded
  window.addEventListener("load", () => layout(true));

  return {
    next: () => goTo(Math.round(current) + 1),
    prev: () => goTo(Math.round(current) - 1),
    goTo,
  };
}
