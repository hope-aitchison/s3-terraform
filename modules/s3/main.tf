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
                "s3:ListBucket"
            ]
            
            resources = [
                aws_s3_bucket.example_bucket.arn
                "${aws_s3_bucket.example_bucket.arn}/*"
            ]
        }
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

# Cross regional replication

#  trust policy - who assumes the role
#  s3 service assumes the role

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "replication" {
  name               = "tf-iam-role-replication"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

# permissions policy - what can it do

data "aws_iam_policy_document" "replication" {
  statement {
    effect = "Allow"

    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]

    resources = [aws_s3_bucket.source.arn]
  }

  statement {
    effect = "Allow"

    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]

    resources = ["${aws_s3_bucket.source.arn}/*"]
  }

  statement {
    effect = "Allow"

    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
    ]

    resources = ["${aws_s3_bucket.destination.arn}/*"]
  }
}

resource "aws_iam_policy" "replication" {
  name   = "tf-iam-role-policy-replication-12345"
  policy = data.aws_iam_policy_document.replication.json
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

resource "aws_s3_bucket" "destination" {
  bucket = "tf-test-bucket-destination-12345"
}

resource "aws_s3_bucket_versioning" "destination" {
  bucket = aws_s3_bucket.destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

# replicates bucket to a different region

resource "aws_s3_bucket_replication_configuration" "replication" {
  region = "eu-central-1"

  # Must have bucket versioning enabled first
  depends_on = [aws_s3_bucket_versioning.example_bucket]

  role   = aws_iam_role.replication.arn
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    id = "examplerule"

    filter {
      prefix = "example"
    }

    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.destination.arn
      storage_class = "STANDARD"
    }
  }
}