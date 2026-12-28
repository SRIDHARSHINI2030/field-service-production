variable "name" {
  description = "Which system this is: test or live."
  type        = string

  validation {
    condition     = contains(["test", "live"], var.name)
    error_message = "There are two systems, test and live."
  }
}

variable "workers" {
  description = "Working machines in the cluster."
  type        = number
}

variable "port" {
  description = "Port of this computer that leads to the gateway of the system."
  type        = number
}

variable "repository" {
  description = "Git repository that says what should run."
  type        = string
  default     = "https://github.com/SRIDHARSHINI2030/field-service-production.git"
}

variable "revision" {
  description = "Branch or commit of that repository."
  type        = string
  default     = "main"
}

variable "restricted_host" {
  description = "Set this on a computer that does not let containers change their out-of-memory score, or that still has cgroup v1."
  type        = bool
  default     = false
}

variable "registry_login" {
  description = "File with a sign-in to the image store (~/.docker/config.json), for as long as the images are not public. In GitHub Actions it ends with the run."
  type        = string
  default     = ""
}

variable "sign_in" {
  description = "Folder with authentication.yaml, which says who may sign in to the cluster without a password."
  type        = string
  default     = "github"
}

variable "disks" {
  description = "Folder with one small disk for each machine (disks.sh). Empty: the databases use the disk of this computer."
  type        = string
  default     = ""
}
