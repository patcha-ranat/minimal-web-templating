#!/usr/bin/env bash
# Build one app's image, push it to Artifact Registry, and roll it out on Cloud Run.
# Usage (from anywhere):  ./scripts/gcp/deploy.sh <app>     e.g. ./scripts/gcp/deploy.sh menu-book
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

APP="${1:-}"
require_app "$APP"
use_workspace gcp "$APP"

IMAGE=$(tf_out gcp image_repo)   # asia-southeast1-docker.pkg.dev/<project>/<repo>/web
# Read region and project from the image address. (The "region" and "project_id"
# outputs aren't saved yet after the first, targeted apply in step 3.2.)
HOST="${IMAGE%%/*}"                 # asia-southeast1-docker.pkg.dev
REGION="${HOST%-docker.pkg.dev}"    # asia-southeast1
PROJECT=$(echo "$IMAGE" | cut -d/ -f2)
if [[ -z "$IMAGE" || -z "$REGION" || -z "$PROJECT" ]]; then
  echo "❌ Can't find the image repository for '$APP'. Run step 3.2 of docs/DEPLOY-GCP.md first:" >&2
  echo "   ./scripts/tf.sh gcp $APP apply -target=google_artifact_registry_repository.app" >&2
  exit 1
fi
VERSION="v$(date +%Y%m%d-%H%M%S)"

echo "🔑 Letting Docker log in to Artifact Registry..."
gcloud auth configure-docker "${REGION}-docker.pkg.dev" --quiet >/dev/null 2>&1

build_and_push "$APP" "$IMAGE" "$VERSION"

SERVICE=$(tf_out gcp service_name)
if [[ -z "$SERVICE" ]]; then
  echo "ℹ️  Cloud Run service not created yet — that's expected on the first push."
  echo "✅ Pushed $IMAGE:$VERSION"
  echo "   Next: ./scripts/tf.sh gcp $APP apply"
  exit 0
fi

echo "🚀 Rolling out the new version (about 1 minute)..."
gcloud run services update "$SERVICE" --project "$PROJECT" --region "$REGION" \
  --image "$IMAGE:$VERSION" --quiet >/dev/null

echo "✅ $APP is live: $(tf_out gcp website_url)  (version $VERSION)"
