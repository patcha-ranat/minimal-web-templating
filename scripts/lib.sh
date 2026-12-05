#!/usr/bin/env bash
# Shared helpers for the scripts in this folder. Not meant to be run directly.
#   source "$(dirname "$0")/../lib.sh"   (from scripts/<cloud>/*.sh)

# Every script runs from the repo root.
cd "$(dirname "${BASH_SOURCE[0]}")/.."

list_apps() {
  for d in apps/*/; do [[ -f "$d/Dockerfile" ]] && basename "$d"; done
}

# require_app <name>: the app must be a folder in apps/ with its own Dockerfile.
require_app() {
  local app="${1:-}"
  if [[ -z "$app" || ! -f "apps/$app/Dockerfile" ]]; then
    [[ -n "$app" ]] && echo "❌ No app called '$app' (expected apps/$app/Dockerfile)." >&2
    echo "Available apps:" >&2
    list_apps | sed 's/^/  - /' >&2
    exit 1
  fi
}

# use_workspace <cloud> <app>: one Terraform workspace per app. Creates it if it doesn't exist,
# then exports TF_WORKSPACE so every terraform call below targets that app's state.
use_workspace() {
  local cloud="$1" app="$2"
  if ! terraform -chdir="terraform/$cloud" workspace list 2>/dev/null | sed 's/^[* ]*//' | grep -qx "$app"; then
    terraform -chdir="terraform/$cloud" workspace new "$app" >/dev/null
    echo "🆕 Created Terraform workspace '$app' in terraform/$cloud"
  fi
  export TF_WORKSPACE="$app"
}

# tf_out <cloud> <name>: one Terraform output of the current workspace, or "" if it doesn't exist.
# Uses JSON so warnings like "No outputs found" can never be mistaken for a value.
tf_out() {
  terraform -chdir="terraform/$1" output -json 2>/dev/null \
    | python3 -c 'import json, sys
try: print(json.load(sys.stdin).get(sys.argv[1], {}).get("value", "") or "")
except Exception: print("")' "$2"
}

# build_and_push <app> <image> <version>: build apps/<app>/Dockerfile for x86 (both clouds run x86).
# The build context is the repo root, so a Dockerfile can use shared files like docker/nginx.conf.
build_and_push() {
  local app="$1" image="$2" version="$3"
  echo "🔍 Checking apps/$app and docker/ for secrets before they go into a public image..."
  ./scripts/check-secrets.sh "apps/$app" docker
  echo "📦 Building apps/$app/Dockerfile for linux/amd64 and pushing..."
  docker buildx build --platform linux/amd64 -f "apps/$app/Dockerfile" \
    -t "$image:latest" -t "$image:$version" --push .
}
