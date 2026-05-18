module "secure_s3_bucket" {
  source = "../../modules/s3"

  bucket_name = var.bucket_name

  environment = "dev"
}