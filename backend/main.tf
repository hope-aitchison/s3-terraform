terraform {
    required_version = ">= 1.5.0" # ask for what version they are using

    required_providers {
        aws = {
            source = "hashicorp/aws"
            version = "~> 6.0"
        }
    }
}

provider "aws" {
    region = "eu-west-2"
}

resource "aws_s3_bucket" "backend_state_bucket" {
    bucket = "terraform-state"

    tags = {
        Name = "terraform-state"
        Environment = "shared"
        ManagedBy = "terraform"
    }
}

resource "aws_bucket_versioning" "terraform-state" {
    bucket = aws_s3_bucket.backend_state_bucket.id
    versioning_configuration {
        status = "Enabled"
    }
}

resource "aws_kms_key" "state-key" {
  description             = "This key is used to encrypt bucket objects"
  deletion_window_in_days = 10
}


resource "aws_s3_bucket_server_side_encryption_configuration" "terraform-state" {
  bucket = aws_s3_bucket.backend_state_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.state-key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform-state" {
  bucket = aws_s3_bucket.backend_state_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" {

  name     = "terraform-locks"
  hash_key = "LockID" # primary partition key
  billing_mode = "PAY_PER_REQUEST"

  attribute = [ # schema for partition key
    {
      name = "LockID"
      type = "S" # string type partition
    }
  ]

  tags = {
    Name = "terraform-state"
    Environment = "shared"
    ManagedBy = "terraform"
  }
}

# state locking now achieved using s3 native locking
# https://developer.hashicorp.com/terraform/language/backend/s3