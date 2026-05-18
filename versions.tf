terraform {
    required_version = "~> 1.8" # ask for what version they are using
    
    required_providers {
        aws = {
            source = "hashicorp/aws"
            version = "~> 6.0" # is this greenfield or being incorporated into existing infrastructure / to be used by other teams
        }
    }
}

# pin versions to avoid configuration drift and unexpected breaking changes