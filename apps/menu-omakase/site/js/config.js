// ✏️ Edit only this file. Save + refresh to see changes.
// PHOTOS: put files in site/images/ and set  photo: "images/your-file.jpg"
//   (no photo → a brushed ink circle is drawn instead). Square photos look best, ~1000 px, < 250 KB.
// One course = one screen. Swipe/scroll moves exactly one course at a time.

export const CONFIG = {
  name: "Sumi",
  subtitle: "Omakase counter · twelve seats",
  seal: "墨", // one character stamped in the red seal
  price: "฿4,800 per guest",
  intro: "Leave it to the chef. The menu follows what the boats and farms bring in today.",

  courses: [
    { name: "Sakizuke", jp: "先付", desc: "Chilled chawanmushi, Hokkaido uni, dashi jelly", photo: "" },
    { name: "Owan", jp: "椀", desc: "Clear clam broth, yuzu peel, mitsuba", photo: "" },
    { name: "Otsukuri", jp: "造り", desc: "Three sashimi: madai, chutoro, aori-ika", photo: "" },
    { name: "Yakimono", jp: "焼物", desc: "Binchotan-grilled nodoguro, sansho, sudachi", photo: "" },
    { name: "Nigiri", jp: "握り", desc: "Eight pieces, one at a time, from the counter", photo: "" },
    { name: "Shokuji", jp: "食事", desc: "Ikura donburi, red miso soup, pickles", photo: "" },
    { name: "Mizugashi", jp: "水菓子", desc: "Shizuoka melon, hojicha warabi mochi", photo: "" },
  ],

  pairing: {
    title: "Sake Pairing",
    price: "฿2,200",
    lines: ["Junmai Daiginjo · Niigata", "Kimoto Junmai · Hyōgo", "Yuzushu · Kōchi"],
  },

  closing: {
    title: "Gochisōsama deshita",
    text: "Dinner at 18:00 and 20:30 · Tuesday to Saturday",
    note: "Please tell us about allergies when you book.",
  },
};
