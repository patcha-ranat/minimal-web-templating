#!/usr/bin/env bash
# Run Terraform for one app. Picks (or creates) the app's workspace, then passes everything else on.
# Usage (from anywhere):
#   ./scripts/tf.sh gcp menu-book init
#   ./scripts/tf.sh gcp menu-book apply -target=google_artifact_registry_repository.app
#   ./scripts/tf.sh aws menu-noir apply -var use_cloudfront=true
#   ./scripts/tf.sh gcp menu-book output website_url
#
# Per-app settings: if terraform/<cloud>/<app>.tfvars exists (git-ignored), it's loaded automatically
# for plan/apply/destroy/import/refresh, on top of the shared terraform.tfvars. Example:
#   terraform/aws/menu-book.tfvars:   use_cloudfront = true
#                                     use_waf        = true
set -euo pipefail
source "$(dirname "$0")/lib.sh"

CLOUD="${1:-}"; APP="${2:-}"
if [[ "$CLOUD" != "gcp" && "$CLOUD" != "aws" ]]; then
  echo "Usage: ./scripts/tf.sh <gcp|aws> <app> <terraform command...>" >&2
  exit 1
fi
require_app "$APP"
shift 2
[[ $# -eq 0 ]] && set -- plan

# init works without a workspace; everything else runs in the app's workspace.
if [[ "$1" == "init" ]]; then
  exec terraform -chdir="terraform/$CLOUD" "$@"
fi
use_workspace "$CLOUD" "$APP"

CMD="$1"; shift
EXTRA=()
if [[ -f "terraform/$CLOUD/$APP.tfvars" ]] && [[ "$CMD" =~ ^(plan|apply|destroy|import|refresh)$ ]]; then
  EXTRA=(-var-file="$APP.tfvars")
fi
echo "▶ terraform/$CLOUD · app '$APP' · terraform $CMD ${EXTRA[*]:-} $*"
exec terraform -chdir="terraform/$CLOUD" "$CMD" ${EXTRA[@]+"${EXTRA[@]}"} "$@"
