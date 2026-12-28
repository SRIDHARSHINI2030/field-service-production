variable "name" {
  description = "Name of the system. It is part of every name."
  type        = string
  default     = "live"

  validation {
    condition     = can(regex("^[a-z]{2,8}$", var.name))
    error_message = "2 to 8 small letters, because the image store allows no other characters."
  }
}

variable "region" {
  description = "Region of Azure. It must have three zones, and PostgreSQL 18."
  type        = string
  default     = "eastus2"
}

variable "machines" {
  description = "Number and size of the machines. Below three there is not one for each zone."
  type = object({
    count = number
    size  = string
  })
  default = {
    count = 3
    size  = "Standard_D4als_v6"
  }
}

variable "database" {
  description = "Size of the database, and whether a second one waits in another zone."
  type = object({
    size    = string
    disk_mb = number
    standby = bool
  })
  default = {
    size    = "GP_Standard_D2ads_v5"
    disk_mb = 131072
    standby = true
  }
}

variable "repository" {
  description = "GitHub repository whose release run may sign in, with the numbers of its owner and of itself. Numbers stay the same when a name is given to somebody else."
  type = object({
    owner         = string
    owner_id      = number
    name          = string
    repository_id = number
  })
}

variable "administrators" {
  description = "Object id of the Entra group whose members look after the cluster. Nobody else can change it."
  type        = string
}

variable "budget" {
  description = "Dollars for a month. At 50, 80 and 100 % an email goes out. This stops nothing, it only tells."
  type = object({
    dollars = number
    email   = string
  })
}

variable "office_addresses" {
  description = "Addresses from which somebody may reach the key vault, and from which Terraform is run."
  type        = list(string)
}
