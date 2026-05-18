locals {
    common_tags = {
        ManagedBy = "Terraform"
        Environment = var.environment
        Project = var.project_name
        Owner = "PlatformTeam"
    }
}

#  cost allocation & governance