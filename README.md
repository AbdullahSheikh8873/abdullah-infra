# abdullah-infra

Infrastructure for the Task Manager DEV environment (Mock Hackathon #1).

- `scripts/create-devops-ec2.sh` creates the DevOps EC2 (key pair, security group, IAM role, instance) with the AWS CLI.
- `scripts/destroy-devops-ec2.sh` removes it again (run after the Terraform destroy pipeline).
- `modules/` reusable Terraform modules: vpc, security-groups, ec2, rds.
- `envs/dev/` DEV environment, `envs/prd/` placeholder for phase 2.
- `Jenkinsfile` Terraform pipeline (D4.1).

## Prerequisites
AWS CLI configured (region set), `curl`, an AWS user that can create EC2 and IAM roles.

## Run D1
```bash
./scripts/create-devops-ec2.sh
```
The script prints `INSTANCE_ID` and `PUBLIC_IP`. The private key is saved to `~/.ssh/abdullah-devops-key.pem` (never committed).

Optional variables: `STUDENT`, `PROJECT`, `AWS_REGION`, `INSTANCE_TYPE`, `VOLUME_GB`, `MY_IP`.

## Credentials / variables (names only)
`TF_VAR_db_password` (Jenkins credential), AWS access comes from the EC2 instance role.
