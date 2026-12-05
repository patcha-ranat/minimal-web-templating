// ✏️ Everything you can change is in this file: names, dishes, prices, photos.
// Save + refresh the browser to see the change (no restart needed with docker compose).
//
// PHOTOS: put the file in site/images/ and set  photo: "images/your-file.jpg"
//   - Leave photo out (or "") and an elegant empty plate is drawn instead.
//   - Best size: 1200 px on the long side, JPG/WebP, under ~250 KB each (fast on phones).
//
// PAGES: the book is built from `pages`, in order. Kinds:
//   intro   – welcome page          { kind, kicker, title, text, signature }
//   list    – a section of dishes   { kind, kicker, title, note, items: [...] }   (4–5 items fit a page)
//   feature – one dish, big photo   { kind, kicker, item: {...} }
//   notes   – small print           { kind, title, lines: [...] }
// Each item: { name, desc, price, photo, tags }   tags: "v" vegetarian · "gf" gluten-free · "spicy" · "signature"
// The book adds the covers and endpapers itself. An odd number of pages gets a blank page at the end.

export const CONFIG = {
  restaurant: {
    name: "Maison Lumière",
    monogram: "ML",
    tagline: "Modern French · Thai soul",
    established: "Est. 2026 · Bangkok",
  },

  currency: { symbol: "฿", position: "before" }, // "before" → ฿1,250 · "after" → 1,250 ฿

  pages: [
    {
      kind: "intro",
      kicker: "Bienvenue",
      title: "A table set for slow evenings",
      text: "Our kitchen follows the market and the seasons. Classic French technique, the herbs and fire of Thailand, and time — the one ingredient we never rush.",
      signature: "Chef Arun & the Lumière team",
    },
    {
      kind: "list",
      kicker: "I",
      title: "To Begin",
      items: [
        { name: "Hokkaido Scallop Crudo", desc: "yuzu, green nam jim, finger lime", price: 690, tags: ["gf"] },
        { name: "Burrata & Heirloom Tomato", desc: "Thai basil oil, aged balsamic", price: 520, tags: ["v"] },
        { name: "Foie Gras Torchon", desc: "tamarind glaze, toasted brioche", price: 890 },
        { name: "Tom Kha Velouté", desc: "coconut, galangal, chanterelles", price: 420, tags: ["v", "gf"] },
      ],
    },
    {
      kind: "feature",
      kicker: "Signature",
      item: {
        name: "Lobster Thermidor",
        desc: "Brittany lobster, red curry beurre blanc, gratinated with Comté.",
        price: 2450,
        photo: "",
        tags: ["signature"],
      },
    },
    {
      kind: "list",
      kicker: "II",
      title: "From the Fire",
      items: [
        { name: "Wagyu Striploin M7", desc: "massaman jus, pommes purée", price: 2900, tags: ["gf"] },
        { name: "Sea Bass en Papillote", desc: "lemongrass, kaffir lime, white wine", price: 1150, tags: ["gf"] },
        { name: "Duck Breast à l'Orange", desc: "lychee, five spice, charred endive", price: 1290 },
        { name: "Wild Mushroom Risotto", desc: "black truffle, aged Parmesan", price: 890, tags: ["v"] },
      ],
    },
    {
      kind: "list",
      kicker: "III",
      title: "Sweet Endings",
      items: [
        { name: "Mango Sticky Rice Soufflé", desc: "coconut crème anglaise", price: 390, tags: ["v", "signature"] },
        { name: "Grand Cru Chocolate", desc: "Chanthaburi pepper, sea salt", price: 420, tags: ["v", "spicy"] },
        { name: "Pandan Crème Brûlée", desc: "palm sugar crust", price: 340, tags: ["v", "gf"] },
        { name: "Cheese from the Trolley", desc: "three cheeses, honeycomb", price: 650, tags: ["v"] },
      ],
    },
    {
      kind: "feature",
      kicker: "Pâtisserie",
      item: {
        name: "Mango Sticky Rice Soufflé",
        desc: "Nam dok mai mango, warm coconut crème anglaise, toasted mung bean.",
        price: 390,
        photo: "",
        tags: ["v"],
      },
    },
    {
      kind: "list",
      kicker: "IV",
      title: "The Cellar",
      note: "by the glass",
      items: [
        { name: "Champagne Brut Réserve", desc: "Montagne de Reims", price: 650 },
        { name: "Chablis Premier Cru", desc: "Burgundy, 2022", price: 520 },
        { name: "Lemongrass Martini", desc: "gin, dry vermouth, lemongrass", price: 420 },
        { name: "Butterfly Pea Tonic", desc: "no alcohol, citrus, tonic", price: 220 },
      ],
    },
    {
      kind: "notes",
      title: "Good to Know",
      lines: [
        "Prices are in Thai baht and subject to 10% service charge and 7% VAT.",
        "Please tell us about any allergies — our kitchen is happy to adapt.",
        "V vegetarian · GF gluten-free · ✦ signature · ♨ spicy",
      ],
    },
  ],

  // Shown under the book after the last page
  footer: {
    address: "88 Sukhumvit Soi 31, Bangkok",
    hours: "Tuesday – Sunday · 18:00 – 23:00",
    phone: "+66 2 000 0000",
    reserveUrl: "", // e.g. "https://www.example.com/reserve" — empty = call button only
  },
};
