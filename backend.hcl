bucket         = "terraform-state"
key            = "platform/s3_terraform.tfstate"
region         = "eu-west-2"
dynamodb_table = "terraform-locks"
encrypt        = true

# terraform init -backend-config=backend.hcl