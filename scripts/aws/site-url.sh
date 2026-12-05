#!/usr/bin/env bash
# Print one app's current link.
#   use_cloudfront = true : https://xxxx.cloudfront.net (never changes)
#   use_cloudfront = false: http://<public-ip> of the running container (changes on every restart)
# Usage (from anywhere):  ./scripts/aws/site-url.sh <app>
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

APP="${1:-}"
require_app "$APP"
use_workspace aws "$APP" >/dev/null

DIST=$(tf_out aws cloudfront_distribution_id)
if [[ -n "$DIST" ]]; then
  tf_out aws website_url
  exit 0
fi

REGION=$(tf_out aws region)
CLUSTER=$(tf_out aws ecs_cluster)
SERVICE=$(tf_out aws ecs_service)
if [[ -z "$CLUSTER" || -z "$SERVICE" || -z "$REGION" ]]; then
  echo "❌ '$APP' isn't deployed yet (no Terraform outputs). See docs/DEPLOY-AWS.md step 3." >&2
  exit 1
fi

TASKS=$(aws ecs list-tasks --region "$REGION" --cluster "$CLUSTER" --service-name "$SERVICE" \
  --desired-status RUNNING --query 'taskArns' --output text)
if [[ -z "$TASKS" || "$TASKS" == "None" ]]; then
  echo "❌ No container is running right now (just starting, or turned off with desired_count=0)." >&2
  exit 1
fi

# Newest running task -> its network interface -> its public IP
ENI=$(aws ecs describe-tasks --region "$REGION" --cluster "$CLUSTER" --tasks $TASKS \
  --query "sort_by(tasks[?lastStatus=='RUNNING'], &startedAt)[-1].attachments[0].details[?name=='networkInterfaceId'].value | [0]" \
  --output text)
if [[ -z "$ENI" || "$ENI" == "None" ]]; then
  echo "❌ The container is still starting. Try again in a minute." >&2
  exit 1
fi

IP=$(aws ec2 describe-network-interfaces --region "$REGION" --network-interface-ids "$ENI" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)
echo "http://$IP"
