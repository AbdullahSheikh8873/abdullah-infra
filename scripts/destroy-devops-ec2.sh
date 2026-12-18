#!/usr/bin/env bash
# Teardown for the DevOps EC2 and its helpers (run AFTER the Terraform destroy pipeline).
set -uo pipefail
STUDENT="${STUDENT:-abdullah}"
PROJECT="${PROJECT:-hackathon-01}"
export AWS_DEFAULT_REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-$(aws configure get region 2>/dev/null || echo ap-south-1)}}"
NAME="${STUDENT}-devops-ec2"; KEY_NAME="${STUDENT}-devops-key"; SG_NAME="${STUDENT}-devops-sg"
ROLE_NAME="${STUDENT}-devops-role"; PROFILE_NAME="${STUDENT}-devops-profile"

IDS=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=${NAME}" "Name=tag:Project,Values=${PROJECT}" \
  "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text)
if [ -n "$IDS" ]; then aws ec2 terminate-instances --instance-ids $IDS >/dev/null; aws ec2 wait instance-terminated --instance-ids $IDS; fi
SG_ID=$(aws ec2 describe-security-groups --filters "Name=group-name,Values=${SG_NAME}" --query 'SecurityGroups[0].GroupId' --output text)
[ "$SG_ID" != "None" ] && aws ec2 delete-security-group --group-id "$SG_ID"
aws ec2 delete-key-pair --key-name "$KEY_NAME"
rm -f "${HOME}/.ssh/${KEY_NAME}.pem"
aws iam remove-role-from-instance-profile --instance-profile-name "$PROFILE_NAME" --role-name "$ROLE_NAME"
aws iam delete-instance-profile --instance-profile-name "$PROFILE_NAME"
aws iam detach-role-policy --role-name "$ROLE_NAME" --policy-arn arn:aws:iam::aws:policy/PowerUserAccess
aws iam delete-role --role-name "$ROLE_NAME"
echo "DevOps EC2 and helpers removed."
