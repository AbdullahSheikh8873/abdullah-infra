provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  prefix = "${var.student}-${var.env}"

  tags = {
    Project   = var.project
    Student   = var.student
    Env       = var.env
    ManagedBy = "terraform"
  }

  # Docker is installed at first boot; the Jenkins app pipelines build and run the containers.
  docker_user_data = <<-EOT
    #!/bin/bash
    set -eux
    apt-get update
    apt-get install -y docker.io rsync
    systemctl enable --now docker
    usermod -aG docker ubuntu
  EOT
}

module "vpc" {
  source = "../../modules/vpc"

  name = local.prefix
  cidr = var.vpc_cidr
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)
  tags = local.tags
}

module "security_groups" {
  source = "../../modules/security-groups"

  name        = local.prefix
  vpc_id      = module.vpc.vpc_id
  devops_cidr = var.devops_cidr
  tags        = local.tags
}

module "frontend" {
  source = "../../modules/ec2"

  name               = "${local.prefix}-frontend"
  instance_type      = var.app_instance_type
  subnet_id          = module.vpc.public_subnet_ids[0]
  security_group_ids = [module.security_groups.frontend_sg_id]
  key_name           = var.key_name
  user_data          = local.docker_user_data
  tags               = local.tags
}

module "backend" {
  source = "../../modules/ec2"

  name               = "${local.prefix}-backend"
  instance_type      = var.app_instance_type
  subnet_id          = module.vpc.public_subnet_ids[1]
  security_group_ids = [module.security_groups.backend_sg_id]
  key_name           = var.key_name
  user_data          = local.docker_user_data
  tags               = local.tags
}

module "rds" {
  source = "../../modules/rds"

  name               = "${local.prefix}-rds"
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [module.security_groups.rds_sg_id]
  instance_class     = var.db_instance_class
  db_name            = var.db_name
  username           = var.db_username
  password           = var.db_password
  tags               = local.tags
}
