terraform {
  required_version = "~> 1.17"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "5.16.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.0"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      # "terraform destroy" stops if somebody has put something of their own into the group.
      prevent_deletion_if_contains_resources = true
    }
  }
}
