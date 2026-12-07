#!/usr/bin/env bash
# Print ASG capacity and internal-ALB target health every N seconds (evidence for scale-out / scale-in).
#   scripts/watch_scaling.sh [interval_seconds]
# Needs: AWS CLI v2 with credentials, terraform (reads names from outputs). Optional: AWS_PROFILE.
set -euo pipefail

INTERVAL="${1:-20}"
TF_DIR="$(cd "$(dirname "$0")/../terraform" && pwd)"
ASG_NAME="$(terraform -chdir="$TF_DIR" output -raw app_asg_name)"
REGION="$(terraform -chdir="$TF_DIR" output -raw aws_region)"
TG_ARN="$(aws autoscaling describe-auto-scaling-groups --region "$REGION" \
  --auto-scaling-group-names "$ASG_NAME" --query 'AutoScalingGroups[0].TargetGroupARNs[0]' --output text)"

echo "Watching ASG $ASG_NAME in $REGION every ${INTERVAL}s (Ctrl+C to stop)"
while true; do
  echo "=== $(date '+%H:%M:%S') ==="
  aws autoscaling describe-auto-scaling-groups --region "$REGION" --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0].{Desired:DesiredCapacity,Min:MinSize,Max:MaxSize,InService:length(Instances[?LifecycleState==`InService`])}' \
    --output table
  aws elbv2 describe-target-health --region "$REGION" --target-group-arn "$TG_ARN" \
    --query 'TargetHealthDescriptions[].{Instance:Target.Id,State:TargetHealth.State}' --output table
  aws autoscaling describe-scaling-activities --region "$REGION" --auto-scaling-group-name "$ASG_NAME" \
    --max-items 3 --query 'Activities[].[StartTime,StatusCode,Description]' --output text
  sleep "$INTERVAL"
done
