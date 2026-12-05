#!/usr/bin/env bash
# Build one app's image, push it to ECR, and roll it out.
# Usage (from anywhere):  ./scripts/aws/deploy.sh <app>     e.g. ./scripts/aws/deploy.sh menu-book
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

APP="${1:-}"
require_app "$APP"
use_workspace aws "$APP"

REPO=$(tf_out aws ecr_repository_url)
if [[ -z "$REPO" ]]; then
  echo "❌ Can't find the ECR repository for '$APP'. Run step 3.2 of docs/DEPLOY-AWS.md first:" >&2
  echo "   ./scripts/tf.sh aws $APP apply -target=aws_ecr_repository.app" >&2
  exit 1
fi
REGISTRY="${REPO%%/*}"                      # 123456789012.dkr.ecr.ap-southeast-1.amazonaws.com
# Read the region from the repository address. (The "region" output isn't saved yet
# after the first, targeted apply in step 3.2.)
REGION=$(echo "$REGISTRY" | cut -d. -f4)   # ap-southeast-1
VERSION="v$(date +%Y%m%d-%H%M%S)"

echo "🔑 Logging Docker in to ECR..."
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

build_and_push "$APP" "$REPO" "$VERSION"

CLUSTER=$(tf_out aws ecs_cluster)
SERVICE=$(tf_out aws ecs_service)
DIST=$(tf_out aws cloudfront_distribution_id)        # empty when use_cloudfront = false
FUNCTION=$(tf_out aws update_origin_function)
if [[ -z "$CLUSTER" || -z "$SERVICE" ]]; then
  echo "ℹ️  ECS service not created yet — that's expected on the first push."
  echo "✅ Pushed $REPO:$VERSION"
  echo "   Next: ./scripts/tf.sh aws $APP apply"
  exit 0
fi

echo "🚀 Restarting $APP with the new image..."
aws ecs update-service --region "$REGION" --cluster "$CLUSTER" --service "$SERVICE" \
  --force-new-deployment --query 'service.serviceName' --output text >/dev/null

echo "⏳ Waiting for the new container to be healthy (2–5 minutes)..."
aws ecs wait services-stable --region "$REGION" --cluster "$CLUSTER" --services "$SERVICE"

if [[ -z "$DIST" ]]; then
  # No CloudFront: visitors use the container's IP, which just changed.
  echo "✅ Live (version $VERSION) — the address changed, send the new one:"
  ./scripts/aws/site-url.sh "$APP"
  exit 0
fi

# The Lambda normally runs by itself when the container starts; running it again is a harmless double-check.
echo "🔗 Making sure CloudFront points at the new container..."
aws lambda invoke --region "$REGION" --function-name "$FUNCTION" --cli-read-timeout 90 /dev/null >/dev/null

echo "⏳ Waiting for CloudFront to pick up the change (a few minutes)..."
aws cloudfront wait distribution-deployed --id "$DIST"

echo "🧹 Clearing the CloudFront cache..."
aws cloudfront create-invalidation --distribution-id "$DIST" --paths "/*" \
  --query 'Invalidation.Id' --output text >/dev/null

echo "✅ $APP is live: $(tf_out aws website_url)  (version $VERSION)"
