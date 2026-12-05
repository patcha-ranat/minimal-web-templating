# 🚀 Deploying to Google Cloud (Cloud Run)

This guide puts **one app** from `apps/` online at a free, permanent HTTPS link like
**`https://menu-book-a1b2c3d4e5-as.a.run.app`** 🔒. There's no domain to buy and no approval to wait for.
Repeat it with another app name to deploy that one too: each app gets its own service, link and Terraform state.
You run every command yourself, top to bottom. Expect about **30 minutes** the first time, then ~5 minutes per extra app.

> Prefer AWS? See [DEPLOY-AWS.md](DEPLOY-AWS.md). Security and DDoS notes: [SECURITY.md](SECURITY.md).

In the commands below, replace **`menu-book`** with the app you're deploying (any folder in `apps/` with a `Dockerfile`).

---

## How it works

```
 Visitor
   │  https://menu-book-xxxx.a.run.app   ← free HTTPS, never changes
   ▼
 Google front end (absorbs network-level DDoS, terminates HTTPS)
   ▼
 Cloud Run service "menu-book" (asia-southeast1, Singapore)
   │  starts the container when someone visits (max 2 copies),
   │  stops it again when nobody has visited for a while
   ▼
 nginx container built from apps/menu-book/Dockerfile  ◄── image in Artifact Registry "menu-book"
```

**One Terraform stack, one workspace per app.** `terraform/gcp/` doesn't know anything about menus:
the app's name is the [Terraform workspace](https://developer.hashicorp.com/terraform/cli/workspaces) name,
and the only contract with an app is *"listen on port 80 and answer `/health`"*.
[`./scripts/tf.sh`](../scripts/tf.sh) picks the right workspace for you.

| File | Creates |
|---|---|
| [main.tf](../terraform/gcp/main.tf) | Artifact Registry (image storage), the Cloud Run service, its own no-permission identity, and the "anyone may view" permission |
| [security.tf](../terraform/gcp/security.tf) | *Optional:* a monthly budget alert for this app |
| [variables.tf](../terraform/gcp/variables.tf) | Settings: project ID, region, name prefix, warm/cold, max copies, on/off, budget |
| [outputs.tf](../terraform/gcp/outputs.tf) | Your link, plus values the deploy script reads |

### Cost (per app)

| Item | Cost |
|---|---|
| Cloud Run, scale to zero (default) | **~$0**. You only pay while a visitor is being served, and the monthly free tier covers far more than a menu needs. |
| Artifact Registry (images, ~20 MB) | ~$0 (0.5 GB free across all apps) |
| HTTPS certificate and link | $0 |
| *Optional:* keep 1 copy always warm (`min_instances = 1`) | ~$7–10 / month, or ~$0.30 / day |

Google's free tier and prices can change. Check the [Cloud Run pricing page](https://cloud.google.com/run/pricing) for exact numbers.

---

## 1. One-time setup

### 1.1 Create a Google Cloud project

1. Go to <https://console.cloud.google.com> and sign in with your Google account.
2. If asked, start the free trial. A card is required, but you won't be charged for this usage.
3. At the top, click the **project picker → New project**. Name it, for example, `menus`, then click **Create**.
4. Note the **Project ID** shown under the name, for example `menus-482915`. It can differ from the name.
5. Make sure billing is linked: **☰ → Billing → "Link a billing account"**, if the console asks.
   Cloud Run needs billing to be on, even when usage is free.

### 1.2 Install and log in to the `gcloud` CLI

```bash
brew install --cask google-cloud-sdk     # or: https://cloud.google.com/sdk/docs/install

gcloud auth login                        # opens the browser: lets YOU run gcloud commands
gcloud auth application-default login   # opens the browser again: lets TERRAFORM act for you
gcloud config set project <your-project-id>
```

Both logins are needed. They're separate on purpose. No key files are created or needed:
**never download a service-account JSON key for this project** (see [SECURITY.md](SECURITY.md)).

### 1.3 Set a budget alert (strongly recommended)

Either let Terraform make one per app — put your **Billing account ID** (Console → Billing → *Account management*)
in `terraform.tfvars` as `billing_account_id = "0123AB-…"` (step 3.1) — or make one by hand:
Console → **☰ → Billing → Budgets & alerts → Create budget** → amount **$5** → keep the default email alerts.

---

## 2. Before you deploy: check the app

Edit the app's `apps/<app>/site/js/config.js` (names, dishes, prices, photos) and check it locally:

```bash
docker compose up --build menu-book      # → http://localhost:8081
```

Then check nothing secret slipped in (the deploy script runs this too, and refuses to deploy if it finds something):

```bash
./scripts/check-secrets.sh apps/menu-book
```

---

## 3. First deployment of an app

Run these from the project folder. Make sure **Docker Desktop is running**.

**3.1 Tell Terraform your project ID and download its plugins** (once for all apps):

```bash
cp terraform/gcp/terraform.tfvars.example terraform/gcp/terraform.tfvars
# open terraform/gcp/terraform.tfvars and replace your-project-id with your real Project ID
./scripts/tf.sh gcp menu-book init
```

**3.2 Create only the image storage first.** Cloud Run can't start until its image exists.
This also creates the app's workspace and switches on the Google APIs it needs:

```bash
./scripts/tf.sh gcp menu-book apply -target=google_artifact_registry_repository.app
```

Type `yes`. (A warning about `-target` is normal.) It takes 1–2 minutes.

**3.3 Build and upload the image:**

```bash
./scripts/gcp/deploy.sh menu-book
```

On the first run it says *"Cloud Run service not created yet — that's expected."* That's fine.

**3.4 Create the website:**

```bash
./scripts/tf.sh gcp menu-book apply
```

Type `yes`. It adds about **3 resources** (4 with a budget) and takes about 1 minute.

**3.5 Get your link:**

```bash
./scripts/tf.sh gcp menu-book output website_url
```

Open it. It works right away, with the padlock 🔒. **This is the link to share.** It never changes.

**Another app?** Run 3.2 → 3.5 again with its name (`menu-omakase`, `menu-noir`, `menu-jardin`, …).

---

## 4. Checking that it's working

| What to check | Command |
|---|---|
| What's my link? | `./scripts/tf.sh gcp menu-book output website_url` |
| Which apps are deployed? | `terraform -chdir=terraform/gcp workspace list` |
| Service status | `gcloud run services describe menu-book --region asia-southeast1 --format 'value(status.url,status.conditions[0].status)'` |
| Logs (visits, errors, 429s) | `gcloud run services logs read menu-book --region asia-southeast1 --limit 30` |
| Security headers | `curl -sI <link> \| grep -iE 'content-security\|strict-transport\|x-frame'` |

**Common problems:**

- **"Select the app first" / "You're in the 'default' workspace":** run Terraform through `./scripts/tf.sh gcp <app> …`, not plain `terraform`.
- **"API has not been used in project … or it is disabled":** Google is still switching the API on. Wait 1–2 minutes and try again.
- **"billing account … is not enabled" / "requires billing":** link a billing account (step 1.1, point 5).
- **"One or more users named in the policy do not belong to a permitted customer":** your Google account belongs to
  an organization that blocks public sites. Use a personal account and project instead.
- **Terraform says "could not find default credentials":** run `gcloud auth application-default login` (step 1.2).
- **"Service name … must be … max 26 characters":** shorten the app's folder name or `name_prefix`.
- **The site shows "Service Unavailable" or the deploy fails at the health check:** check the logs (row 4 above).
- **The first visit takes 1–2 seconds:** that's the cold start after a quiet spell. See step 6.

---

## 5. Updating an app later

1. Edit its files and check locally with `docker compose up menu-book`.
2. Publish:

```bash
./scripts/gcp/deploy.sh menu-book
```

It checks for secrets, builds `apps/menu-book/Dockerfile`, uploads it, and switches Cloud Run to the new
version in about **2 minutes**. **The link stays the same, and there's no downtime.**

---

## 6. Warm, cold, off

```bash
./scripts/tf.sh gcp menu-book apply -var min_instances=1   # always warm: no first-visit wait (~$0.30/day)
./scripts/tf.sh gcp menu-book apply                        # back to scale-to-zero (~$0)
./scripts/tf.sh gcp menu-book apply -var enabled=false     # OFF: visitors get "403 Forbidden"
./scripts/tf.sh gcp menu-book apply -var enabled=true      # ON again (instant, same link)
```

Each app is separate: changing one never touches the others. To keep a setting for one app, put it in
`terraform/gcp/menu-book.tfvars` (git-ignored, e.g. `min_instances = 1`); `./scripts/tf.sh` loads it automatically.

---

## 7. Delete an app

```bash
./scripts/tf.sh gcp menu-book destroy
terraform -chdir=terraform/gcp workspace select default && terraform -chdir=terraform/gcp workspace delete menu-book
```

This removes that app's website and images. ⚠️ Its link stops working, and redeploying later gives a
**different** link. To remove the whole project: Console → **☰ → IAM & Admin → Settings → Shut down**.

---

## Notes

- **Keep `terraform/gcp/terraform.tfstate.d/` safe.** It's how Terraform remembers what it created, one folder per app.
  It's excluded from git on purpose, along with `terraform.tfvars`. For a team, move it to a private,
  versioned GCS bucket — see [SECURITY.md](SECURITY.md#terraform-state).
- **Everything in `apps/<app>/site/` is public.** Anyone can read it with "view source". Never put keys or private notes there.
- **Images are built for `linux/amd64`** because Cloud Run runs on x86. On an Apple-chip Mac the deploy script handles this.
- **`max_instances = 2`** caps how many copies can run, so even a flood of visits can't run up a big bill. See [SECURITY.md](SECURITY.md).
- **Who can do what:** you (via `gcloud` and Terraform) manage everything; `allUsers` gets only `roles/run.invoker`,
  which means "may open the website". The container itself has no permissions at all.
