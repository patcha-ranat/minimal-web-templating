# 🔒 Security

These sites are public, read-only menus: no logins, no forms, no database, no secrets at runtime.
So the realistic risks are **(1) a traffic flood that runs up the bill or takes the site down**,
**(2) a secret leaking** through git, a Docker image or the Terraform state, and **(3) the page being abused**
(framed, injected into, used to phish). This page says what protects against each, and what doesn't.

---

## 1. Floods and DDoS

Defence is layered. The edge (Google / AWS) absorbs volume, the infrastructure caps the cost, and the container turns away abusive clients.

| Layer | Google Cloud (Cloud Run) | AWS (ECS Fargate) | Where |
|---|---|---|---|
| **Network-level (L3/L4) DDoS** (SYN floods, UDP reflection…) | ✅ Google front end, always on, free | ✅ Shield Standard on CloudFront, free. ⚠️ IP mode has no edge in front. | — |
| **Cost ceiling** | ✅ `max_instances = 2` × 80 concurrent requests. Overflow gets `429`, never more (billed) containers. Validation stops values above 10. | ✅ fixed `desired_count`, no autoscaling: a flood can't add containers | [gcp/main.tf](../terraform/gcp/main.tf), [aws/ecs.tf](../terraform/aws/ecs.tf) |
| **Edge rate limit per IP + bad-IP lists** | ➖ needs Cloud Armor + a load balancer + a domain (see "Going further") | ✅ `use_waf = true`: per-IP rate limit (`waf_rate_limit`/5 min), AWS IP-reputation list, known-bad-inputs rules | [aws/security.tf](../terraform/aws/security.tf) |
| **Edge caching** (most requests never reach the container) | ➖ (Cloud Run has no cache) | ✅ CloudFront caches 5 min | [aws/cdn.tf](../terraform/aws/cdn.tf) |
| **Origin hidden** | ✅ only reachable through Google's front end | ✅ with CloudFront, the security group only accepts CloudFront's IP ranges | [aws/network.tf](../terraform/aws/network.tf) |
| **Per-IP rate limit in the container** | ✅ 20 req/s per visitor, bursts of 80, max 30 connections → `429` | ✅ same | [docker/default.conf.template](../docker/default.conf.template) |
| **Slow-client (slowloris) and junk requests** | ✅ 10 s header/body timeouts, 1 KB body limit, only `GET`/`HEAD`, Cloud Run request timeout 10 s | ✅ same, minus the Cloud Run timeout | same |
| **Billing alarm** | ✅ `billing_account_id` → budget alert per app at 50/90/100 % | ✅ `budget_email` → account budget + forecast alert | `security.tf` |

**How the container knows who a visitor is.** Behind Cloud Run or CloudFront, every request arrives from the
proxy, so nginx would see one IP for everyone. The proxy appends the real visitor IP as the **last** entry of
`X-Forwarded-For`, and visitors can't forge that entry, so Terraform sets `RATE_LIMIT_KEY=$client_ip` there.
In AWS IP mode there is no proxy and the header could be faked, so it stays on the socket IP (`$remote_addr`).
That is also the default for local Docker.

**Honest limits.**
- A large, distributed L7 flood (many IPs, each under the limits) is only stopped by an edge WAF. On GCP that is
  Cloud Armor; on AWS, `use_waf`. Without one, the caps above keep **the bill** small, but the site can be slow
  or return `429` while the flood lasts.
- **Data transfer is the one cost that scales with traffic**, even with capped containers. Budget alerts are your alarm for it.
  On AWS, CloudFront caching plus WAF keep it low.

**Recommended setups**

| Audience | GCP | AWS |
|---|---|---|
| Friends, a small restaurant, a QR code on tables | defaults + budget alert | `use_cloudfront = true` + `budget_email` |
| Public / marketing / anything that might be targeted | + Cloud Armor (see below) | `use_cloudfront = true` + `use_waf = true` + budget |

### Going further on GCP: Cloud Armor

Cloud Armor (per-IP rate limits, geo/IP rules, Google's adaptive DDoS protection) attaches to an **external HTTPS
load balancer**, not to Cloud Run directly. That needs a domain you own and costs about $18+/month for the load
balancer, plus Cloud Armor policy and rule fees. It isn't built here so the default stays ~$0. When you need it:
create a serverless NEG for the service, a backend service with a Cloud Armor policy (`rate_based_ban` rule),
a URL map with a managed certificate, and set the Cloud Run `ingress` to `INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER`
so nobody can bypass the load balancer.

---

## 2. Secret leaks

**This project needs no secrets.** Terraform and the deploy scripts use your own logged-in session
(`gcloud auth application-default login` / `aws configure sso`). The containers run with **no permissions at all**.
So the rule is simple: nothing secret should ever be in this folder.

| Guard | What it does |
|---|---|
| [`.gitignore`](../.gitignore) | Never commits Terraform state, `*.tfvars`, `.env*`, `*.pem`/`*.key`/`*.p12`, credential/service-account JSON, `.aws/` |
| [`.dockerignore`](../.dockerignore) | **Allow-list**: only `apps/` and `docker/` reach the Docker build at all, so `.env`, keys, state and `.git` can't end up in an image |
| Each `Dockerfile` | Copies only `apps/<app>/site/` and deletes any dotfiles from it. nginx also refuses to serve `/.anything` |
| [`scripts/check-secrets.sh`](../scripts/check-secrets.sh) | Looks for cloud keys, private keys, tokens and password-like strings. **Runs automatically before every deploy** and stops it if anything is found. Uses [gitleaks](https://github.com/gitleaks/gitleaks) too when installed |
| `./scripts/check-secrets.sh --install-hook` | Runs the same check before every `git commit` (recommended, once per clone) |
| GCP container identity | Its own service account with **zero roles** (not the default Compute account, which often has Editor) |
| AWS Lambda role | Can only list/describe tasks of **its own cluster** and update **its own** CloudFront distribution |

**Things to never do**
- Put an API key or password in `apps/<app>/site/`. **Everything there is public**: anyone can "view source".
  If a page ever needs a secret, it needs a backend. That's a different project.
- Download a GCP service-account key or create long-lived AWS keys for CI. Use Workload Identity Federation
  (GitHub Actions → GCP) or OIDC roles (GitHub Actions → AWS) instead.
- Paste credentials into chat, screenshots, issues or commit messages.

**If a secret did leak:** revoke/rotate it first (the old value is in git history and maybe in pushed images),
then remove it from the code. Deleting the file alone is not enough.

### Terraform state

State lists every resource and its settings, and in general can hold sensitive values, so treat it as private.
It's git-ignored and lives in `terraform/<cloud>/terraform.tfstate.d/<app>/` on your machine. That's fine for one person.
For a team, or so a lost laptop doesn't orphan the cloud resources, move it to a remote backend:

```hcl
# terraform/gcp/backend.tf: private bucket with versioning + uniform access
terraform {
  backend "gcs" {
    bucket = "<project-id>-tfstate"
    prefix = "menus"          # workspaces become menus/<app>.tfstate
  }
}

# terraform/aws/backend.tf: private bucket with versioning, encryption and native locking
terraform {
  backend "s3" {
    bucket       = "<account-id>-tfstate"
    key          = "menus/terraform.tfstate"   # workspaces go under env:/<app>/
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

Then run `./scripts/tf.sh <cloud> <any-app> init -migrate-state`.

---

## 3. Abuse of the page itself

Every response carries these headers ([docker/security-headers.conf](../docker/security-headers.conf)):

| Header | Effect |
|---|---|
| `Content-Security-Policy` | Only the site's own scripts run (no inline scripts, no `eval`), styles only from the site and Google Fonts, no inline `style=""` attributes, no plugins, no `<base>` hijack, no form posts |
| `frame-ancestors 'none'` + `X-Frame-Options: DENY` | The menu can't be embedded in someone else's page (click-jacking / fake-restaurant pages) |
| `Strict-Transport-Security` | Browsers stay on HTTPS after the first visit (Cloud Run, CloudFront) |
| `X-Content-Type-Options: nosniff` | Files are only treated as what they are |
| `Referrer-Policy`, `Permissions-Policy`, `Cross-Origin-Opener-Policy` | No referrer leakage, no camera/mic/location access, isolated browsing context |

The apps also **escape every text value** from `config.js` before putting it in the page, so a stray `<` or a copied
snippet can't inject HTML.

**If you change an app**, keep it CSP-friendly: no inline `<script>`, no `style="…"` attributes (set styles from JS
with `el.style.setProperty`, as the café menu does). For a new external resource (a map, analytics, another font
host), add its domain to the matching CSP directive. Open the browser console: violations show up there.

---

## 4. Supply chain and patching

- Base image `nginx:1.30-alpine` follows nginx's **stable** line. Every deploy rebuilds, so it picks up patch releases.
  For fully reproducible builds, pin a digest (`nginx:1.30-alpine@sha256:…`) and bump it on purpose.
- AWS ECR scans every pushed image (`scan_on_push`). On GCP, turn on Artifact Analysis in the console if you want the same (paid per image).
- Terraform providers are pinned by major version and locked by `.terraform.lock.hcl` (commit it).
- The apps have **no npm dependencies** and no build step: nothing third-party runs in the browser except Google Fonts' CSS.

## 5. Checklist before going public

- [ ] `./scripts/check-secrets.sh` prints "No secrets found", and `--install-hook` is set up
- [ ] Budget alert set (`billing_account_id` / `budget_email`, or by hand)
- [ ] MFA on the cloud account; no long-lived keys lying around
- [ ] AWS: `use_cloudfront = true` (and `use_waf = true` for anything public-facing)
- [ ] `curl -sI <link>` shows `content-security-policy` and `strict-transport-security`
- [ ] Terraform state backed up or moved to a private remote backend
