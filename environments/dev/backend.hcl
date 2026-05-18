bucket         = "terraform-state"
key            = "platform/dev/terraform.tfstate"
region         = "eu-west-2"
dynamodb_table = "terraform-locks"
encrypt        = true

#  this way we can isolate the state per stage environment
# no variables used within this file because it's processed first before terraform loads any other file type