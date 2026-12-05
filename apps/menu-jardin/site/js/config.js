// ✏️ Edit only this file. Save + refresh to see changes.
// PHOTOS: put files in site/images/ and set  photo: "images/croissant.jpg"
//   Square photos look best, ~1000 px, < 250 KB. No photo → a soft pastel tile with the item's initial.
// filters: any words you like; each becomes a chip at the top (e.g. "vegan", "gluten-free").
// Tap an item to open its detail sheet (bigger photo, description, allergens).

export const CONFIG = {
  name: "Jardin",
  tagline: "Café · Pâtisserie · Garden",
  hours: "Daily 08:00 – 18:00",
  currency: "฿",

  sections: [
    {
      title: "Coffee & Tea",
      items: [
        { name: "Flat White", short: "Double ristretto, silky milk", desc: "Our house blend from Chiang Rai: cocoa, red fruit, a long sweet finish.", price: 120, filters: ["coffee"], allergens: "Milk (oat available)", tint: "#E9DCC9" },
        { name: "Iced Pandan Latte", short: "Espresso, pandan, coconut milk", desc: "Pandan syrup made in-house each morning, shaken with coconut milk over ice.", price: 140, filters: ["coffee", "vegan"], allergens: "Coconut", tint: "#DDE5CF" },
        { name: "Ceremonial Matcha", short: "Uji matcha, whisked to order", desc: "Stone-ground first-flush matcha, whisked with water at 75°C. Add milk if you like.", price: 150, filters: ["vegan", "gluten-free"], allergens: "—", tint: "#D3DEC0" },
        { name: "Butterfly Pea Lemonade", short: "Blue to violet with lemon", desc: "Watch it change colour when you stir in the lemon.", price: 110, filters: ["vegan", "gluten-free"], allergens: "—", tint: "#D9D7EA" },
      ],
    },
    {
      title: "Pâtisserie",
      items: [
        { name: "Butter Croissant", short: "72-hour laminated dough", desc: "French AOP butter, three days of folding and resting. Best before 11 am.", price: 95, filters: ["vegetarian"], allergens: "Gluten, milk, egg", tint: "#EFDDBF" },
        { name: "Pistachio Escargot", short: "Pistachio cream, flaky swirl", desc: "Sicilian pistachio cream rolled in croissant dough, finished with crushed nuts.", price: 135, filters: ["vegetarian"], allergens: "Gluten, milk, egg, nuts", tint: "#E1E6CC" },
        { name: "Lemon Tart", short: "Sablé, lemon curd, meringue", desc: "Sharp lemon curd in a crisp sablé shell, torched Italian meringue.", price: 160, filters: ["vegetarian"], allergens: "Gluten, milk, egg", tint: "#F2E6B8" },
        { name: "Mango Coconut Cake", short: "No flour, no dairy", desc: "Almond and coconut sponge, fresh mango, coconut cream.", price: 170, filters: ["vegan", "gluten-free"], allergens: "Nuts, coconut", tint: "#F3D9BF" },
      ],
    },
    {
      title: "From the Kitchen",
      items: [
        { name: "Garden Toast", short: "Sourdough, avocado, herbs", desc: "Country sourdough, smashed avocado, pickled shallot, garden herbs, chili oil.", price: 220, filters: ["vegan"], allergens: "Gluten", tint: "#DCE4CF" },
        { name: "Croque Madame", short: "Ham, Comté, béchamel, egg", desc: "Brioche, smoked ham, aged Comté, béchamel and a sunny egg.", price: 260, filters: [], allergens: "Gluten, milk, egg", tint: "#EADBC6" },
        { name: "Granola Bowl", short: "Yogurt, seasonal fruit, honey", desc: "House granola with oats and seeds, Greek yogurt, fruit of the day.", price: 190, filters: ["vegetarian", "gluten-free"], allergens: "Milk, nuts", tint: "#EEDFD4" },
      ],
    },
  ],

  note: "Please let us know about allergies. Prices include VAT.",
};
