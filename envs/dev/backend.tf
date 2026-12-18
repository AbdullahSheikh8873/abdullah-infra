terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Bucket is created once by scripts/create-state-bucket.sh. Locking uses the S3 native lockfile.
  backend "s3" {
    bucket       = "abdullah-tfstate-hackathon01-8873"
    key          = "dev/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
