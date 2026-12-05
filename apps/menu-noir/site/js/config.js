// ✏️ Edit only this file. Save + refresh to see changes.
// PHOTOS: put files in site/images/ and set  photo: "images/negroni.jpg"
//   Portrait photos (4:5) look best, ~900 px wide, < 250 KB. No photo → a brass line drawing of the glass.
// glass: "coupe" | "rocks" | "highball" | "wine" | "flute"  (used only when there is no photo)

export const CONFIG = {
  name: "Verre Noir",
  tagline: "Cocktails & wine · after dark",
  currency: "฿",

  categories: [
    {
      title: "Signatures",
      note: "Our own recipes",
      items: [
        { name: "Smoked Old Fashioned", notes: "Bourbon · smoked palm sugar · orange bitters", price: 420, glass: "rocks", photo: "" },
        { name: "Jasmine Martini", notes: "Gin · jasmine tea vermouth · lemon oil", price: 380, glass: "coupe", photo: "" },
        { name: "Noir Negroni", notes: "Mezcal · Campari · cacao vermouth", price: 400, glass: "rocks", photo: "" },
        { name: "Lemongrass Collins", notes: "Vodka · lemongrass · soda · lime", price: 360, glass: "highball", photo: "" },
      ],
    },
    {
      title: "Classics",
      note: "Done properly",
      items: [
        { name: "Daiquiri", notes: "Aged rum · lime · cane sugar", price: 340, glass: "coupe", photo: "" },
        { name: "Manhattan", notes: "Rye · sweet vermouth · Angostura", price: 380, glass: "coupe", photo: "" },
        { name: "French 75", notes: "Gin · lemon · Champagne", price: 420, glass: "flute", photo: "" },
      ],
    },
    {
      title: "Wine",
      note: "By the glass",
      items: [
        { name: "Blanc de Blancs", notes: "Champagne · France", price: 650, glass: "flute", photo: "" },
        { name: "Sancerre", notes: "Loire · Sauvignon Blanc", price: 520, glass: "wine", photo: "" },
        { name: "Barolo", notes: "Piedmont · Nebbiolo · 2018", price: 790, glass: "wine", photo: "" },
      ],
    },
    {
      title: "Zero",
      note: "No alcohol",
      items: [
        { name: "Garden Spritz", notes: "Cucumber · elderflower · tonic", price: 220, glass: "highball", photo: "" },
        { name: "Cold Brew Tonic", notes: "Single origin · tonic · orange", price: 200, glass: "highball", photo: "" },
      ],
    },
  ],

  footer: "Open nightly 19:00 – 01:00 · Please drink responsibly",
};
