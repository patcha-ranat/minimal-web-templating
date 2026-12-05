# 🚀 Deploying to AWS (ECS Fargate)

> Prefer Google Cloud? See [DEPLOY-GCP.md](DEPLOY-GCP.md): free HTTPS link, no approval wait.
> Security and DDoS notes: [SECURITY.md](SECURITY.md).

This guide puts **one app** from `apps/` online. You don't need to buy a domain.
Repeat it with another app name to deploy that one too: each app gets its own container, link and Terraform state.
You run every command yourself, top to bottom. Expect about **30–45 minutes** the first time.

In the commands below, replace **`menu-book`** with the app you're deploying (any folder in `apps/` with a `Dockerfile`).

---

## Two modes: pick with one switch

| | **Without CloudFront** (default) | **With CloudFront** | **CloudFront + WAF** |
|---|---|---|---|
| Link | `http://13.229.x.x` (the container's IP) | `https://d1a2b3c4xyz.cloudfront.net` | same |
| Link changes? | ⚠️ **Yes**, on every restart | ✅ Never | ✅ Never |
| HTTPS padlock | ❌ "Not secure" | ✅ | ✅ |
| DDoS / abuse protection | Container rate limit only | + Shield Standard, edge caching | + per-IP rate limit, bad-IP lists at the edge |
| Needs account approval? | No | Yes: AWS must enable CloudFront | Yes |
| Cost per app | ≈ $7 / month | ≈ $7 / month | ≈ $15 / month |

The switches are `use_cloudfront` and `use_waf` in [terraform/aws/variables.tf](../terraform/aws/variables.tf)
(or `-var use_cloudfront=true` per app). Start without CloudFront, then switch once AWS approves it ([step 6](#6-switching-to-cloudfront-and-waf-later)).
**For anything public-facing beyond friends and family, use CloudFront + WAF.**

---

## How it works

**One Terraform stack, one workspace per app.** `terraform/aws/` doesn't know anything about menus:
the app's name is the Terraform workspace name, and resources are named after it (`menu-book`, `menu-book-web`, …).
The only contract with an app is *"listen on port 80 and answer `/health`"*. [`./scripts/tf.sh`](../scripts/tf.sh) picks the workspace for you.

**With CloudFront (+ WAF):**

```
 Visitor
   │  https://d1a2b3c4xyz.cloudfront.net   ← free, and it never changes
   ▼
 AWS WAF (optional) ── blocks IPs over the rate limit, known-bad IPs and exploit patterns
   ▼
 CloudFront  ── free HTTPS, Shield Standard, caches pages close to visitors
   │  http://ec2-x-x-x-x.ap-southeast-1.compute.amazonaws.com
   ▼
 ECS Fargate Spot task "menu-book" (nginx, built from apps/menu-book/Dockerfile)   ◄── image in ECR
   ▲   firewall: port 80 open to CloudFront only
   │
 Lambda ── every time the container starts it gets a new IP; the Lambda points CloudFront at it.
```

**Without CloudFront:** `Visitor ── http://13.229.x.x ──► the Fargate task` (port 80 open to everyone).

Everything runs in **Singapore (`ap-southeast-1`)**, except WAF for CloudFront, which AWS requires in `us-east-1`.
📐 Full picture: [docs/architecture-aws.html](architecture-aws.html).

### Monthly cost per app (running 24/7)

| Item | Cost |
|---|---|
| Fargate **Spot**, 0.25 vCPU / 0.5 GB | ~$3.40 |
| Public IPv4 address for the container | ~$3.65 |
| CloudFront, Lambda, ECR, logs | ~$0 (free tier / pennies) |
| *Optional:* WAF (web ACL + 3 rules + requests) | ~$8 + $0.60 per million requests |
| **Total** | **≈ $7 / month**, **≈ $15** with WAF |

Turning an app **off** ([step 7](#7-turn-an-app-off--on-to-save-money)) drops its cost to almost **$0**.

---

## 1. One-time setup

### 1.1 Log the AWS CLI in to your account

Don't use your root account's keys. Best: **IAM Identity Center** (`aws configure sso`), which gives
short-lived credentials and no key on disk. Otherwise: AWS console → **IAM → Users → Create user**
(e.g. `menus-admin`), attach **AdministratorAccess**, then **Security credentials → Create access key → "Command Line Interface"**.

```bash
aws configure          # or: aws configure sso
# Default region name:   ap-southeast-1
aws sts get-caller-identity   # should print your account number
```

Keys live only in `~/.aws/`, never in this repo. Never paste them into chat, code, or screenshots.

### 1.2 Make sure the "default VPC" exists in Singapore

```bash
aws ec2 describe-vpcs --region ap-southeast-1 --filters Name=isDefault,Values=true --query 'Vpcs[].VpcId'
```

If this prints `[]` (empty), create one. It's free: `aws ec2 create-default-vpc --region ap-southeast-1`

### 1.3 Protect your account (strongly recommended)

- **Turn on MFA** for the root user and for your admin user: console → your account name → **Security credentials → Assign MFA device**.
- **Budget alert:** set `budget_email` for **one** app (step 3.4), or console → **Billing → Budgets → Create budget** → **$15**.

### 1.4 (For CloudFront mode) Ask AWS to enable CloudFront

New accounts may get *"Your account must be verified before you can add new CloudFront resources"*.
Open **Support → Create case → Account and billing** (free) and ask them to enable CloudFront.
It usually takes a few hours to 2 days. Meanwhile, use the mode without CloudFront.

---

## 2. Before you deploy: check the app

Edit the app's `apps/<app>/site/js/config.js` and check it locally:

```bash
docker compose up --build menu-book      # → http://localhost:8081
./scripts/check-secrets.sh apps/menu-book
```

---

## 3. First deployment of an app

Run these from the project folder. Make sure **Docker Desktop is running**.

**3.1 Download the Terraform plugins** (once for all apps):

```bash
./scripts/tf.sh aws menu-book init
```

**3.2 Create only the image storage (ECR) first.** The website can't start until its image exists:

```bash
./scripts/tf.sh aws menu-book apply -target=aws_ecr_repository.app
```

Type `yes` when asked. (A warning about `-target` is normal.)

**3.3 Build and upload the image:**

```bash
./scripts/aws/deploy.sh menu-book
```

On the first run it says *"ECS service not created yet — that's expected."* That's fine.

**3.4 Create everything else:**

```bash
./scripts/tf.sh aws menu-book apply
# with CloudFront + WAF and a budget alert:
./scripts/tf.sh aws menu-book apply -var use_cloudfront=true -var use_waf=true -var budget_email=you@example.com
```

Type `yes`. About **8 resources** without CloudFront (≈2 minutes), **~18** with CloudFront (5–10 minutes), +1 with WAF.

> 💡 **Save per-app settings** instead of typing `-var …` every time: create `terraform/aws/menu-book.tfvars`
> (git-ignored) with e.g. `use_cloudfront = true` and `use_waf = true`. `./scripts/tf.sh` loads it automatically.

**3.5 Get your link:**

```bash
./scripts/aws/site-url.sh menu-book
```

- **Without CloudFront:** prints `http://<ip>`. If the container is still starting, wait a minute and retry.
- **With CloudFront:** prints `https://xxxx.cloudfront.net`. Wait **5–10 minutes** before opening it.

**Another app?** Run 3.2 → 3.5 again with its name.

---

## 4. Checking that it's working

| What to check | Command |
|---|---|
| What's my link? | `./scripts/aws/site-url.sh menu-book` |
| Which apps are deployed? | `terraform -chdir=terraform/aws workspace list` |
| Is the container running? | `aws ecs describe-services --region ap-southeast-1 --cluster menu-book --services menu-book --query 'services[0].{running:runningCount,desired:desiredCount,events:events[0:3].message}'` |
| Container logs | `aws logs tail /ecs/menu-book --region ap-southeast-1 --since 30m` |
| *(CloudFront)* Did the Lambda run? | `aws logs tail /aws/lambda/menu-book-update-origin --region ap-southeast-1 --since 1h` |
| *(WAF)* What got blocked? | Console → **WAF & Shield → Web ACLs (Global / us-east-1) → menu-book-cdn → Sampled requests** |

**Common problems:**

- **"Select the app first" / "You're in the 'default' workspace":** run Terraform through `./scripts/tf.sh aws <app> …`.
- **Without CloudFront, the page doesn't load but `curl http://<ip>/health` prints `ok`:** the browser
  switched to `https://`. Type the address with `http://` yourself.
- **Without CloudFront, the old IP stopped working:** the container restarted. Run `./scripts/aws/site-url.sh menu-book`.
- **With CloudFront, a 502 / 504 error page:** the container is (re)starting. Wait about 5 minutes.
- **With CloudFront, still "example.com" after 15 minutes:** run the Lambda by hand (safe any time):
  `aws lambda invoke --region ap-southeast-1 --function-name menu-book-update-origin /dev/stdout`
- **"use_waf = true needs use_cloudfront = true":** WAF attaches to CloudFront; turn both on.
- **The container keeps getting stopped / `FARGATE_SPOT` capacity errors:** switch to regular Fargate (~$15/month):
  `./scripts/tf.sh aws menu-book apply -var use_spot=false`

---

## 5. Updating an app later

```bash
./scripts/aws/deploy.sh menu-book
```

It checks for secrets, builds `apps/menu-book/Dockerfile`, uploads it, restarts the container and waits until it's healthy (≈5 minutes).
Without CloudFront the IP **changes** (the new link is printed); with CloudFront it also clears the cache and the link stays the same.

---

## 6. Switching to CloudFront (and WAF) later

Once AWS confirms CloudFront is enabled on your account:

```bash
printf 'use_cloudfront = true\nuse_waf        = true\n' > terraform/aws/menu-book.tfvars   # saved per-app settings
./scripts/tf.sh aws menu-book apply
```

(Leave out the `use_waf` line for CloudFront without WAF.)

This adds CloudFront and the Lambda (5–10 minutes), points CloudFront at the running container, closes direct
access to the IP, and tells nginx to rate-limit by the visitor IP CloudFront passes on. Then get the
permanent link with `./scripts/aws/site-url.sh menu-book`.

---

## 7. Turn an app off / on (to save money)

```bash
./scripts/tf.sh aws menu-book apply -var desired_count=0   # OFF: costs almost $0
./scripts/tf.sh aws menu-book apply -var desired_count=1   # ON again (~3 minutes, ~10 with CloudFront)
```

If you turned CloudFront on with `-var` instead of `menu-book.tfvars`, pass it here too
(`-var use_cloudfront=true`), or Terraform switches it back to the default. Saving it in the `.tfvars` file avoids that.

---

## 8. Delete an app

```bash
./scripts/tf.sh aws menu-book destroy
terraform -chdir=terraform/aws workspace select default && terraform -chdir=terraform/aws workspace delete menu-book
```

This removes everything Terraform created for that app, including its images.

---

## Notes

- **Keep `terraform/aws/terraform.tfstate.d/` safe** (one folder per app). It's excluded from git on purpose.
  For a team, move it to a private, encrypted, versioned S3 bucket — see [SECURITY.md](SECURITY.md#terraform-state).
- **Everything in `apps/<app>/site/` is public.** Never put keys or private notes there.
- **Without CloudFront, the site is plain HTTP.** Nothing is typed into a menu, so this is safe, just less polished.
- **Images are built for `linux/amd64`** because Fargate Spot only runs on x86. The deploy script handles this on Apple-chip Macs.
