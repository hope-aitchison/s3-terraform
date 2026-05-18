# S3 bucket

# I’m structuring this as reusable modules with isolated environment configurations 
# Scales better for landing-zone style deployments

resource "aws_s3_bucket" "example_bucket" {
    name = var.bucket_name

    tags = locals.default_tags
}

# Bucket versioning - protects against accidental deletion or overwrites, recovery of data

resource "aws_s3_bucket_versioning" "example_bucket" {
    bucket = aws_s3_bucket.example_bucket.id
    versioning_configuration {
        status = "Enabled"
    }
}

# S3 KMS key

resource "aws_kms_key" "s3-key" {
  description             = "This key is used to encrypt bucket objects - encryption at rest"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3-key.arn
      sse_algorithm     = "aws:kms" # more management than sse-s3 but more granular control
    }
  }
}

# public access block -  recommended unless strong business requirement otherwise
# blocks any public acls or policy

resource "aws_s3_bucket_public_access_block" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# lifecycle policies - how often is the data accessed, storage options
# here all data is moved to Glacier storage after 1 year

resource "aws_s3_bucket_lifecycle_configuration" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    id = "rule-1"
    status = "Enabled"

    transition {
        days = 365
        storage_class = "GLACIER"
    }
  }

# for multipart upload cleanup 

  rule {
    id     = "cleanup-multipart"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# who can access the bucket
# bucket policy associated with the bucket - have to explicitly allow roles / users

resource "aws_s3_bucket_policy" "example_bucket" {
    bucket = aws_s3_bucket.example_bucket.id
    policy = jsonencode({

    Version = "2012-10-17"
    Statement = [

        # restrict to TLS traffic only - more secure
        {
            sid = "RestrictToTLSRequestsOnly"
            action = "s3:*"
            effect = "Deny"
                resources = [
                    aws_s3_bucket.example_bucket.arn,
                    "${aws_s3_bucket.example_bucket.arn}/*"
                ]
            condition = {
                Bool = {
                    #  denies any non-HTTPS traffic
                    "aws:SecureTransport" = "false" 
                }
            }
            principal = "*"
        },
        {
            sid = "AllowAccessForSingleRole"
            effect = "Allow"
            principal = {
                type = "AWS"
                identifiers = "arn:aws:iam::123456789012:role/application"
            }

            actions = [
                "s3:GetObject",
                "s3:PutObject",
            ]
            
            resources = [
                aws_s3_bucket.example_bucket.arn
                "${aws_s3_bucket.example_bucket.arn}/*"
            ]
        }
        # # denies all access
        # # This ensures even misconfigured IAM policies cannot expose the bucket publicly
        # {
        #     Sid = "DenyPublicAccess"
        #     Action = "s3:*"
        #     Effect = "Deny"
        #         Resource = [
        #         aws_s3_bucket.example_bucket.arn,
        #         "${aws_s3_bucket.example_bucket.arn}/*"
        #     ]
        #     Principal = "*"
        # }
        ]
    })
}

# AWS best practice

resource "aws_s3_bucket_ownership_controls" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}