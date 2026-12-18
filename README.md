# abdullah-infra

Infrastructure for the Task Manager application (Mock Hackathon #1). It contains the AWS CLI script that creates the DevOps EC2 server (D1), the Terraform code for the DEV environment (D2) and the Jenkins pipeline that runs Terraform with an approval step and a destroy option (D4.1).

![Architecture](docs/architecture.png)

The other three repos: `abdullah-ansible` (configures the DevOps server), `abdullah-frontend`, `abdullah-backend`.

## What gets created
| Where | What |
|---|---|
| `scripts/create-devops-ec2.sh` (AWS CLI) | DevOps EC2 (t3.medium, Ubuntu 22.04), key pair, security group (22, 8080, 3000, 9090 only from your IP /32), IAM role + instance profile |
| `modules/vpc` | VPC `10.20.0.0/16`, 2 public + 2 private subnets, internet gateway, route tables |
| `modules/security-groups` | frontend (80/443 public), backend (5000 from the frontend SG) and RDS (5432 from the backend SG) security groups |
| `modules/ec2` | frontend and backend EC2 (Docker installed by user_data) |
| `modules/rds` | PostgreSQL 16, `db.t3.micro`, private subnets, not publicly accessible |
| `envs/dev` | wires the modules together, S3 remote state with locking |
| `envs/prd` | placeholder for phase 2 |

Naming is `<student>-<env>-<component>`. Every resource carries the tags `Project=hackathon-01`, `Student=abdullah`, `Env=dev|devops`, `ManagedBy=terraform|aws-cli`.

## Prerequisites
- AWS CLI configured with a region (`aws configure`) and a user that can create EC2, VPC, RDS, S3 and IAM roles
- Terraform >= 1.10 (for the S3 native lock file), `curl`, `bash`
- On the DevOps server these are installed by the Ansible repo, and AWS access comes from the instance role (no access keys)

## How to run
1. **D1, DevOps EC2** (once, from your laptop):
   ```bash
   ./scripts/create-devops-ec2.sh
   ```
   It prints `INSTANCE_ID` and `PUBLIC_IP`. The private key is saved to `~/.ssh/abdullah-devops-key.pem` and is never committed.
   Optional variables: `STUDENT`, `PROJECT`, `AWS_REGION`, `INSTANCE_TYPE`, `VOLUME_GB`, `MY_IP`.
2. **Remote state bucket** (once):
   ```bash
   ./scripts/create-state-bucket.sh
   ```
   Creates a private, versioned, encrypted S3 bucket. Locking uses the Terraform S3 native lock file (`use_lockfile = true`).
3. **Configure the DevOps server** with the `abdullah-ansible` repo (Jenkins, Prometheus, Grafana).
4. **Terraform pipeline** (D4.1): create a Jenkins Pipeline job from this repo (`Jenkinsfile`, Poll SCM). Stages: format check, validate, init (S3 backend), plan (plan text archived as `tfplan.txt`), **manual approval**, apply, publish `terraform output`.
   - Tick the boolean parameter **DESTROY** to plan and destroy the environment. It asks for approval first.
5. Locally (optional): `cd envs/dev && terraform init && terraform plan -var-file=dev.tfvars` (needs `TF_VAR_db_password`).

After a successful apply, `terraform plan` shows no changes.

## Security notes
- The DB password is never in Git: Jenkins injects it as `TF_VAR_db_password` from a credential.
- RDS is in private subnets (no NAT gateway, to save cost) and only the backend security group can reach port 5432.
- SSH (22) and node_exporter (9100) on the app servers are open only to the DevOps EC2 public IP `/32` (`devops_cidr` in `envs/dev/dev.tfvars`). The DevOps EC2 is in the default VPC, so a security group reference is not possible; the `/32` is the tightest option. Update `devops_cidr` if you recreate the DevOps server.
- Nothing allows SSH or the database from `0.0.0.0/0`.

## Variables and credentials (names only)
- Terraform variables: `region`, `project`, `student`, `env`, `vpc_cidr`, `devops_cidr`, `key_name`, `app_instance_type`, `db_instance_class`, `db_name`, `db_username`, `db_password` (secret)
- Jenkins credential: `db-password` (Secret text)
- Script variables: `STUDENT`, `PROJECT`, `AWS_REGION`, `INSTANCE_TYPE`, `VOLUME_GB`, `MY_IP`

## Teardown
1. Run the Jenkins pipeline with **DESTROY** ticked and approve.
2. `./scripts/destroy-devops-ec2.sh` removes the DevOps EC2, its security group, key pair and IAM role.
3. Optionally empty and delete the state bucket.
