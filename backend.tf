terraform {
    backend "s3" {}
}

#  environment specific config exists in the env/stage .hcl files
# Backend configuration cannot use Terraform variables because Terraform must initialize state before evaluating configuration

# backend "s3"
        # +
# backend.hcl values
        # ↓
# Configured remote backend