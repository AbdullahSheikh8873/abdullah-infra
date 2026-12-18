variable "name" {
  description = "Name prefix, e.g. abdullah-dev"
  type        = string
}

variable "vpc_id" {
  description = "VPC the groups belong to"
  type        = string
}

variable "devops_cidr" {
  description = "DevOps EC2 public IP as /32 (allowed for SSH and node_exporter)"
  type        = string
}

variable "backend_port" {
  description = "Backend API port"
  type        = number
  default     = 5000
}

variable "db_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
