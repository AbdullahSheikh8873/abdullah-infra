variable "region" {
  description = "AWS region"
  type        = string
}

variable "project" {
  description = "Project tag"
  type        = string
}

variable "student" {
  description = "Student name (naming and tags)"
  type        = string
}

variable "env" {
  description = "Environment name"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "devops_cidr" {
  description = "DevOps EC2 public IP as /32"
  type        = string
}

variable "key_name" {
  description = "Existing EC2 key pair used for SSH"
  type        = string
}

variable "app_instance_type" {
  description = "Instance type of the frontend and backend EC2s"
  type        = string
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_username" {
  description = "Database master username"
  type        = string
}

variable "db_password" {
  description = "Database master password (TF_VAR_db_password from a Jenkins credential, never in Git)"
  type        = string
  sensitive   = true
}
