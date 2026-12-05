#!/usr/bin/env bash
# Look for secrets (cloud keys, private keys, tokens, passwords) before they leak.
# Everything in apps/<app>/site/ is published to the internet, so it must never contain one.
#
#   ./scripts/check-secrets.sh                 scan the whole repo (git-tracked + untracked files)
#   ./scripts/check-secrets.sh apps/menu-book  scan specific paths (deploy.sh does this automatically)
#   ./scripts/check-secrets.sh --staged        scan only files staged for commit
#   ./scripts/check-secrets.sh --install-hook  run --staged automatically before every `git commit`
#
# Uses gitleaks (https://github.com/gitleaks/gitleaks, `brew install gitleaks`) when installed,
# plus a built-in pattern check that needs nothing. Exit code 1 = something found.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${1:-}" == "--install-hook" ]]; then
  hook=".git/hooks/pre-commit"
  printf '#!/usr/bin/env bash\nexec ./scripts/check-secrets.sh --staged\n' > "$hook"
  chmod +x "$hook"
  echo "✅ Installed $hook — every commit is now checked for secrets."
  exit 0
fi

# Files to check
if [[ "${1:-}" == "--staged" ]]; then
  FILES=$(git diff --cached --name-only --diff-filter=ACM)
elif [[ $# -gt 0 ]]; then
  FILES=$(find "$@" -type f -not -path '*/.terraform/*' 2>/dev/null)
else
  FILES=$(git ls-files --cached --others --exclude-standard)
fi
[[ -z "$FILES" ]] && exit 0

found=0

# 1. Files that are secrets by their name alone
BAD_NAMES='(^|/)(\.env(\..*)?|.*\.pem|.*\.key|.*\.p12|.*\.pfx|id_rsa.*|.*credentials.*\.json|.*service-account.*\.json|.*-sa\.json|terraform\.tfstate.*|.*\.tfvars)$'
while IFS= read -r f; do
  [[ "$f" == *.example ]] && continue
  if [[ "$f" =~ $BAD_NAMES ]]; then
    echo "🚫 $f — this kind of file holds secrets/state; keep it out of git and images" >&2
    found=1
  fi
done <<< "$FILES"

# 2. Secret-looking content
PATTERNS=(
  'AKIA[0-9A-Z]{16}'                                   # AWS access key id
  'aws_secret_access_key'                              # AWS credentials file
  '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'              # any private key
  '"private_key"[[:space:]]*:'                         # Google service-account key JSON
  'AIza[0-9A-Za-z_-]{35}'                              # Google API key
  'gh[pousr]_[A-Za-z0-9]{36}'                          # GitHub token
  'xox[abposr]-[A-Za-z0-9-]{10,}'                      # Slack token
  'sk_live_[0-9a-zA-Z]{20,}'                           # Stripe live key
  '(password|passwd|secret|api[_-]?key|token)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"'[:space:]]{8,}'
)
while IFS= read -r f; do
  [[ -f "$f" ]] || continue
  case "$f" in *.png|*.jpg|*.jpeg|*.webp|*.avif|*.gif|*.ico|*.zip|*.lock.hcl|scripts/check-secrets.sh) continue;; esac
  for p in "${PATTERNS[@]}"; do
    if hits=$(grep -nEi -- "$p" "$f" 2>/dev/null); then
      echo "🚫 $f — looks like a secret:" >&2
      echo "$hits" | head -3 | cut -c1-160 | sed 's/^/     line /' >&2
      found=1
      break
    fi
  done
done <<< "$FILES"

# 3. gitleaks, if available, for anything the patterns above miss
if command -v gitleaks >/dev/null 2>&1; then
  tmp=$(mktemp -d)
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    mkdir -p "$tmp/$(dirname "$f")" && cp "$f" "$tmp/$f"
  done <<< "$FILES"
  gitleaks dir "$tmp" --no-banner --redact >/dev/null 2>&1 || { echo "🚫 gitleaks found a secret (run: gitleaks dir . --redact)" >&2; found=1; }
  rm -rf "$tmp"
fi

if [[ $found -ne 0 ]]; then
  echo "" >&2
  echo "Remove the secret (and rotate it if it was ever pushed or deployed). See docs/SECURITY.md." >&2
  exit 1
fi
echo "🔒 No secrets found."
