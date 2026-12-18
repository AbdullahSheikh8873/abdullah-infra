resource "aws_security_group" "frontend" {
  name        = "${var.name}-frontend-sg"
  description = "Frontend web server"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name}-frontend-sg" })
}

resource "aws_security_group" "backend" {
  name        = "${var.name}-backend-sg"
  description = "Backend API server"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name}-backend-sg" })
}

resource "aws_security_group" "rds" {
  name        = "${var.name}-rds-sg"
  description = "RDS database"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name}-rds-sg" })
}

# internet -> frontend (80/443)
resource "aws_vpc_security_group_ingress_rule" "frontend_http" {
  security_group_id = aws_security_group.frontend.id
  description       = "HTTP from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "frontend_https" {
  security_group_id = aws_security_group.frontend.id
  description       = "HTTPS from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# DevOps EC2 -> SSH and node_exporter. The DevOps EC2 lives in another VPC, so its public IP is used.
resource "aws_vpc_security_group_ingress_rule" "frontend_ssh" {
  security_group_id = aws_security_group.frontend.id
  description       = "SSH from the DevOps EC2"
  cidr_ipv4         = var.devops_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "frontend_node_exporter" {
  security_group_id = aws_security_group.frontend.id
  description       = "node_exporter from the DevOps EC2"
  cidr_ipv4         = var.devops_cidr
  from_port         = 9100
  to_port           = 9100
  ip_protocol       = "tcp"
}

# frontend -> backend API port only
resource "aws_vpc_security_group_ingress_rule" "backend_api" {
  security_group_id            = aws_security_group.backend.id
  description                  = "API from the frontend"
  referenced_security_group_id = aws_security_group.frontend.id
  from_port                    = var.backend_port
  to_port                      = var.backend_port
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "backend_ssh" {
  security_group_id = aws_security_group.backend.id
  description       = "SSH from the DevOps EC2"
  cidr_ipv4         = var.devops_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "backend_node_exporter" {
  security_group_id = aws_security_group.backend.id
  description       = "node_exporter from the DevOps EC2"
  cidr_ipv4         = var.devops_cidr
  from_port         = 9100
  to_port           = 9100
  ip_protocol       = "tcp"
}

# backend -> RDS database port only
resource "aws_vpc_security_group_ingress_rule" "rds_db" {
  security_group_id            = aws_security_group.rds.id
  description                  = "PostgreSQL from the backend"
  referenced_security_group_id = aws_security_group.backend.id
  from_port                    = var.db_port
  to_port                      = var.db_port
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = {
    frontend = aws_security_group.frontend.id
    backend  = aws_security_group.backend.id
  }

  security_group_id = each.value
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
