#!/usr/bin/env bash
# D1 - Creates the DevOps EC2 (Jenkins + Prometheus + Grafana host) with the AWS CLI only.
# Creates: key pair, security group + ingress rules, IAM role + instance profile, EC2 instance.
# No secrets in this file. The private key is written to ~/.ssh (never into the repo).
# Safe to re-run: existing resources are reused, an existing instance is not duplicated.
set -euo pipefail

STUDENT="${STUDENT:-abdullah}"
PROJECT="${PROJECT:-hackathon-01}"
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-$(aws configure get region 2>/dev/null || true)}}"
REGION="${REGION:-ap-south-1}"
INSTANCE_TYPE="${INSTANCE_TYPE:-t3.medium}"
VOLUME_GB="${VOLUME_GB:-30}"

NAME="${STUDENT}-devops-ec2"
KEY_NAME="${STUDENT}-devops-key"
KEY_FILE="${HOME}/.ssh/${KEY_NAME}.pem"
SG_NAME="${STUDENT}-devops-sg"
ROLE_NAME="${STUDENT}-devops-role"
PROFILE_NAME="${STUDENT}-devops-profile"
export AWS_DEFAULT_REGION="$REGION"

# Only your own public IP may reach SSH / Jenkins / Grafana / Prometheus.
MY_IP="${MY_IP:-$(curl -s https://checkip.amazonaws.com | tr -d '[:space:]')}"
[ -n "$MY_IP" ] || { echo "Could not detect your public IP. Run: MY_IP=x.x.x.x $0"; exit 1; }
CIDR="${MY_IP}/32"

TAGS="{Key=Project,Value=${PROJECT}},{Key=Student,Value=${STUDENT}},{Key=Env,Value=devops},{Key=ManagedBy,Value=aws-cli}"

echo "Region=${REGION}  Type=${INSTANCE_TYPE}  Allowed IP=${CIDR}"

# 0. Already exists? Then just report it.
EXISTING=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=${NAME}" "Name=tag:Project,Values=${PROJECT}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
if [ -n "$EXISTING" ]; then
  IP=$(aws ec2 describe-instances --instance-ids "$EXISTING" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
  echo "Instance already exists."
  echo "INSTANCE_ID=${EXISTING}"
  echo "PUBLIC_IP=${IP}"
  exit 0
fi

# 1. Key pair (private key saved locally only)
mkdir -p "${HOME}/.ssh"
if aws ec2 describe-key-pairs --key-names "$KEY_NAME" >/dev/null 2>&1; then
  [ -f "$KEY_FILE" ] || { echo "Key pair ${KEY_NAME} exists in AWS but ${KEY_FILE} is missing. Delete the key pair and re-run."; exit 1; }
  echo "Key pair ${KEY_NAME} exists - reusing."
else
  aws ec2 create-key-pair --key-name "$KEY_NAME" --key-type ed25519 \
    --tag-specifications "ResourceType=key-pair,Tags=[${TAGS}]" \
    --query KeyMaterial --output text > "$KEY_FILE"
  chmod 400 "$KEY_FILE"
  echo "Key pair created: ${KEY_FILE}"
fi

# 2. Security group in the default VPC
VPC_ID=$(aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)
[ "$VPC_ID" != "None" ] || { echo "No default VPC in ${REGION}."; exit 1; }
SG_ID=$(aws ec2 describe-security-groups --filters "Name=group-name,Values=${SG_NAME}" "Name=vpc-id,Values=${VPC_ID}" \
  --query 'SecurityGroups[0].GroupId' --output text)
if [ "$SG_ID" = "None" ]; then
  SG_ID=$(aws ec2 create-security-group --group-name "$SG_NAME" --description "${STUDENT} DevOps EC2 (your IP only)" \
    --vpc-id "$VPC_ID" \
    --tag-specifications "ResourceType=security-group,Tags=[${TAGS},{Key=Name,Value=${SG_NAME}}]" \
    --query GroupId --output text)
  echo "Security group created: ${SG_ID}"
fi
for PORT in 22 8080 3000 9090; do   # SSH, Jenkins, Grafana, Prometheus
  aws ec2 authorize-security-group-ingress --group-id "$SG_ID" --protocol tcp --port "$PORT" --cidr "$CIDR" \
    >/dev/null 2>&1 || true        # rule may already exist
done

# 3. IAM role + instance profile (Jenkins runs Terraform with this, no access keys on the server)
TRUST='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
if ! aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1; then
  aws iam create-role --role-name "$ROLE_NAME" --assume-role-policy-document "$TRUST" \
    --tags "Key=Project,Value=${PROJECT}" "Key=Student,Value=${STUDENT}" "Key=Env,Value=devops" "Key=ManagedBy,Value=aws-cli" >/dev/null
  # PowerUserAccess: enough for VPC/EC2/RDS/S3 via Terraform, no IAM admin rights.
  aws iam attach-role-policy --role-name "$ROLE_NAME" --policy-arn arn:aws:iam::aws:policy/PowerUserAccess
  echo "IAM role created: ${ROLE_NAME}"
fi
if ! aws iam get-instance-profile --instance-profile-name "$PROFILE_NAME" >/dev/null 2>&1; then
  aws iam create-instance-profile --instance-profile-name "$PROFILE_NAME" \
    --tags "Key=Project,Value=${PROJECT}" "Key=Student,Value=${STUDENT}" "Key=Env,Value=devops" "Key=ManagedBy,Value=aws-cli" >/dev/null
  aws iam add-role-to-instance-profile --instance-profile-name "$PROFILE_NAME" --role-name "$ROLE_NAME"
  echo "Instance profile created, waiting for IAM to propagate..."
  sleep 15
fi

# 4. Latest Ubuntu 22.04 AMI (from Canonical's public SSM parameter)
AMI_ID=$(aws ssm get-parameter \
  --name /aws/service/canonical/ubuntu/server/22.04/stable/current/amd64/hvm/ebs-gp2/ami-id \
  --query Parameter.Value --output text)

# 5. Launch (IMDSv2 only, encrypted gp3 root volume). Retry: new instance profiles can take a moment.
INSTANCE_ID=""
for TRY in 1 2 3 4 5; do
  if INSTANCE_ID=$(aws ec2 run-instances \
      --image-id "$AMI_ID" --instance-type "$INSTANCE_TYPE" --key-name "$KEY_NAME" \
      --security-group-ids "$SG_ID" --iam-instance-profile "Name=${PROFILE_NAME}" \
      --block-device-mappings "DeviceName=/dev/sda1,Ebs={VolumeSize=${VOLUME_GB},VolumeType=gp3,DeleteOnTermination=true,Encrypted=true}" \
      --metadata-options "HttpTokens=required,HttpEndpoint=enabled,HttpPutResponseHopLimit=2" \
      --tag-specifications "ResourceType=instance,Tags=[${TAGS},{Key=Name,Value=${NAME}}]" \
                           "ResourceType=volume,Tags=[${TAGS},{Key=Name,Value=${NAME}-root}]" \
      --query 'Instances[0].InstanceId' --output text 2>/tmp/run-instances.err); then
    break
  fi
  echo "run-instances failed (try ${TRY}/5): $(cat /tmp/run-instances.err)"; sleep 10; INSTANCE_ID=""
done
[ -n "$INSTANCE_ID" ] || { echo "Could not launch the instance."; exit 1; }

aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"
PUBLIC_IP=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)

echo
echo "INSTANCE_ID=${INSTANCE_ID}"
echo "PUBLIC_IP=${PUBLIC_IP}"
echo "SSH: ssh -i ${KEY_FILE} ubuntu@${PUBLIC_IP}"
