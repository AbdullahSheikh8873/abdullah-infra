#!/usr/bin/env bash
# Creates the S3 bucket for Terraform remote state (AWS CLI, run once). Safe to re-run.
set -euo pipefail

BUCKET="${BUCKET:-abdullah-tfstate-hackathon01-8873}"   # must match envs/dev/backend.tf
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-$(aws configure get region 2>/dev/null || echo ap-southeast-1)}}"
PROJECT="${PROJECT:-hackathon-01}"
STUDENT="${STUDENT:-abdullah}"

if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "Bucket ${BUCKET} already exists."
else
  if [ "$REGION" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
  else
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
      --create-bucket-configuration "LocationConstraint=${REGION}"
  fi
  echo "Bucket created: ${BUCKET}"
fi

aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-tagging --bucket "$BUCKET" \
  --tagging "TagSet=[{Key=Project,Value=${PROJECT}},{Key=Student,Value=${STUDENT}},{Key=Env,Value=dev},{Key=ManagedBy,Value=aws-cli}]"
echo "State bucket ready: s3://${BUCKET} (versioned, encrypted, private)"
