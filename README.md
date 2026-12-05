# ✦ Minimal Web Templating

Small, elegant one-page websites (menus, cards, invitations), each with **its own Dockerfile**, deployed by
**one shared, app-agnostic Terraform template** to Google Cloud Run or AWS ECS.
The deployment never changes. Only `apps/` does.

```
apps/<app>/             ← the only thing you change: a site + a Dockerfile
docker/                 ← shared nginx config + security headers (Dockerfiles copy them)
terraform/gcp|aws/      ← one template, one Terraform workspace per app
scripts/                ← tf.sh <cloud> <app> · <cloud>/deploy.sh <app> · check-secrets.sh
docs/                   ← deploy guides, security, architecture diagrams
```

Design rules for every app: **simple, clean, elegant, minimal**, one considered palette, and **smooth on phones**.
That means no scroll-linked JavaScript writing to the page, nothing animated except `transform`/`opacity`,
no full-screen canvases, and no blur filters. See [Performance](#performance-why-it-stays-smooth-on-phones).

---

## The apps

| App | Concept | Palette | Interaction | Local |
|---|---|---|---|---|
| **[menu-book](apps/menu-book/)** | *Maison Lumière*, fine dining. The menu is a leather-bound book | oxblood leather · gold foil · ivory paper · espresso | **Scroll turns the pages** in 3D. Side by side on desktop; one page at a time on phones (turned pages stack on the left). Arrow buttons and ←/→ keys too | [:8081](http://localhost:8081) |
| **[menu-omakase](apps/menu-omakase/)** | *Sumi*, a tasting counter. One course per screen | washi paper · sumi ink · vermilion seal | Native snap scrolling course by course, an ink circle (ensō) drawn per course, and a red progress hairline | [:8082](http://localhost:8082) |
| **[menu-noir](apps/menu-noir/)** | *Verre Noir*, a cocktail and wine bar | ink black · deep emerald · champagne · brass | Sticky category tabs and swipeable card rows. Each glass shape is drawn in brass until you add a photo | [:8083](http://localhost:8083) |
| **[menu-jardin](apps/menu-jardin/)** | *Jardin*, a café and pâtisserie | cream · sage · olive · terracotta blush | Filter chips (vegan, gluten-free, …), a photo grid, and a **bottom sheet** with details and allergens | [:8084](http://localhost:8084) |

Every app works **without photos**: each draws an elegant placeholder (an empty porcelain plate, an ensō,
a glass outline, a pastel tile) until you add real ones.

---

## 1. Run it on your computer

You only need **[Docker Desktop](https://www.docker.com/products/docker-desktop/)**.

```bash
docker compose up --build              # all apps → http://localhost:8081 … 8084
docker compose up --build menu-book    # just one
```

Your `apps/<app>/site/` folder is used directly, so **save a file and refresh the browser** to see the change.
Test on your phone over the same Wi-Fi: `http://<your-computer-ip>:8081` (`ipconfig getifaddr en0` on a Mac).

There's no build step, no `npm install` and no backend. It's plain HTML/CSS/JS served by nginx.

---

## 2. Make it yours ✏️

Each app has **one file to edit: `apps/<app>/site/js/config.js`**. It holds the names, dishes, prices and photos,
and the top of the file explains every field.

**Adding photos:** put the file in `apps/<app>/site/images/`, then set `photo: "images/your-file.jpg"` on the item.
Keep photos about **1000–1200 px** on the long side and **under ~250 KB** (JPG or WebP), so pages turn instantly on phones.
Photos are lazy-loaded and cached by phones for a week.

**Colours:** each app's palette is the block of variables at the top of `apps/<app>/site/css/style.css`.

| App | Notable `config.js` options |
|---|---|
| menu-book | `pages`, each one of `intro` · `list` (4–5 dishes fit a page) · `feature` (one dish, big arched photo) · `notes`. Tags: `v` `gf` `spicy` `signature`. `currency` before/after. `footer` with address, hours, phone, booking link |
| menu-omakase | `courses` (one screen each), `pairing`, `seal` (the character in the red stamp) |
| menu-noir | `categories` → tabs and rows; `glass`: `coupe` `rocks` `highball` `wine` `flute` |
| menu-jardin | `sections`; any words in `filters` become chips; `allergens`; `tint` colours the photo-less tile |

---

## 3. Add a new app

1. Copy the closest app: `cp -R apps/menu-jardin apps/my-wedding`
2. Change `apps/my-wedding/site/…` however you like. Update the folder name inside its `Dockerfile`.
3. Add it to [docker-compose.yml](docker-compose.yml) with the next port.
4. Deploy it like any other app: `./scripts/tf.sh gcp my-wedding apply -target=…` (see the guides).
   **No Terraform changes needed.**

**The contract between an app and the infrastructure.** This is all Terraform knows about an app:

- `apps/<app>/Dockerfile` exists. It's built with the **repo root** as context, so it can `COPY docker/…`.
- The container listens on **port 80** (`container_port`) and answers **`GET /health` with 200** (`health_path`).
- The folder name is lowercase letters, digits and hyphens, at most 26 characters. It becomes the service name and part of the link.

Because each app has its own Dockerfile, an app can be built completely differently, for example a Vite/React
multi-stage build. It only has to end in a container that keeps that contract.

---

## 4. Putting an app online

| | **Google Cloud: Cloud Run** ⭐ recommended | **AWS: ECS Fargate** |
|---|---|---|
| Guide | **[docs/DEPLOY-GCP.md](docs/DEPLOY-GCP.md)** | **[docs/DEPLOY-AWS.md](docs/DEPLOY-AWS.md)** |
| Link | `https://menu-book-xxxx.a.run.app` | `http://<ip>`, or `https://xxxx.cloudfront.net` |
| HTTPS 🔒 | ✅ right away | with CloudFront (needs a support ticket on new accounts) |
| Cost per app | ~$0 (scale to zero) | ~$7 / month (~$15 with WAF) |

In short (Google Cloud, after the one-time setup in the guide):

```bash
./scripts/tf.sh gcp menu-book init
./scripts/tf.sh gcp menu-book apply -target=google_artifact_registry_repository.app
./scripts/gcp/deploy.sh menu-book        # secret scan → build apps/menu-book/Dockerfile → push
./scripts/tf.sh gcp menu-book apply      # creates the Cloud Run service
./scripts/gcp/deploy.sh menu-book        # every later update: one command, same link, no downtime
```

📐 Architecture diagrams: [docs/architecture-gcp.html](docs/architecture-gcp.html) · [docs/architecture-aws.html](docs/architecture-aws.html)
(open in a browser).

---

## 5. Security 🔒

Full details in **[docs/SECURITY.md](docs/SECURITY.md)**. The short version:

- **Floods / DDoS:** Google's front end, or CloudFront with Shield, absorbs network attacks. A capped number of containers
  means a flood can't run up the bill. nginx rate-limits each visitor, allows only GET/HEAD, and cuts off slow clients.
  Optional on AWS: **WAF** with a per-IP rate limit and AWS's bad-IP lists (`use_waf = true`).
  Budget alerts: `billing_account_id` (GCP) or `budget_email` (AWS).
- **Secrets:** none are needed. The Docker build context is an **allow-list** (`apps/` + `docker/` only).
  Every deploy runs **`scripts/check-secrets.sh`** first and refuses to ship a key. State, tfvars, `.env` and key files are git-ignored.
  Run `./scripts/check-secrets.sh --install-hook` once to check every commit too.
- **Headers:** a strict Content-Security-Policy, no framing, HSTS, nosniff and more on every response.
  All text from `config.js` is HTML-escaped.
- **Least privilege:** the containers have no cloud permissions, and the AWS Lambda is scoped to its own cluster and distribution.

> Everything in `apps/<app>/site/` is **public**: anyone can view the source. Never put keys or private notes there.

---

## Performance: why it stays smooth on phones

The anniversary page this template grew out of stuttered on phones because, **on every scroll frame**, it
(1) redrew a full-screen canvas of ~85 particles at 2× resolution, (2) moved three `blur(50px)` blobs, and
(3) wrote CSS variables onto `<html>`, which makes the browser recheck the styles of the **whole page**.
On top of that came `backdrop-filter` glass panels.

The book here does the opposite:

- A sticky stage plus a tall scroll track. Each frame changes only **`transform` and `opacity`**, on the
  **2–3 pages around you**. The others are hidden and get no GPU layer.
- Values are only written when they change, and the animation loop **sleeps** when the book is still.
- It eases toward the scroll position the same way at 60 Hz and 120 Hz, so it feels identical on ProMotion phones.
- Phone address-bar show/hide resizes are ignored, and the stage uses `svh` units, so nothing jumps.
- The background is painted once and fixed. Headers are solid colour, with no `backdrop-filter`.
- `prefers-reduced-motion` is respected: pages switch without the 3D turn.

Measured in Chrome on a phone-sized screen with the **CPU slowed 4×**, scrolling steadily:
**menu-book ≈ 60 fps with 1 frame over 33 ms**, against **≈ 46 fps with 12 slow frames** for the anniversary page.

The other three menus use **no JavaScript while scrolling at all**. They rely on native CSS scroll-snap,
a CSS scroll-driven progress bar (compositor-only), and one-time `IntersectionObserver` reveals.

---

## Ideas: what else this template is good for

Anything that's *one beautiful page, shared by link or QR code, edited in one config file*:

| Idea | How it would work |
|---|---|
| 💌 **Invitation e-card** (wedding, birthday, launch) | An envelope opens on tap, the card unfolds with the same 3D technique as the book, then details, a map link, an "add to calendar" `.ics` download and an RSVP link to a Google Form. No backend |
| 💍 **Wedding website** | Our story (book pages), schedule, dress code with a palette swatch, venue map, FAQ, gift registry links |
| 🎂 **Countdown / save-the-date** | A big countdown to the date, then it flips to "Today!" with confetti. Basically the anniversary page, made generic |
| 🏨 **Hotel room / villa guide** | Wi-Fi details (tap to copy), house rules, check-out time, local recommendations, a QR code on the bedside table |
| 🍷 **Wine list / tasting notes** | The noir layout with region filters and tasting-note sheets |
| 🧁 **Daily specials board** | A single card that reads `specials.json`, so staff can change today's dishes without a redeploy |
| 🖼 **Portfolio / lookbook** | A photographer's or designer's work as a page-turning book, one project per spread |
| 💼 **Digital business card** | Name, title, tap-to-call/email/LINE, a `.vcf` "save contact" download, a QR code |
| 🎟 **Event programme** | Agenda as a timeline, speakers as flip cards, venue map, "now on stage" based on the clock |
| 🙏 **Thank-you / memorial page** | A quiet, typographic page with a photo story and guestbook links |
| 🗺 **Real-estate one-pager** | Gallery, floor plan, key facts, and a "book a viewing" link |
| 🧧 **Greeting e-card** (New Year, Songkran, Christmas) | A short animated scene and a personal message from the URL (`?to=Nok`), so one deploy can send many cards |

Each would be a new folder in `apps/` with its own Dockerfile. The infrastructure doesn't change.
