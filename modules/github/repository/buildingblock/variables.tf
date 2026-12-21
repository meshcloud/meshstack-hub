variable "archive_repo_on_destroy" {
  type        = bool
  default     = true
  description = "Whether to archive github repository when destroying the terraform resource, or delete it. Defaults to true (archive)."
}

variable "repo_description" {
  type        = string
  default     = "created by github-repo-building-block"
  description = "Description of the GitHub repository"
}

variable "repo_name" {
  type        = string
  default     = "github-repo"
  description = "Name of the GitHub repository"

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,100}$", var.repo_name))
    error_message = "repo_name must contain only letters, digits, underscores or hyphens and be at most 100 characters."
  }
}

variable "repo_visibility" {
  type        = string
  default     = "private"
  description = "Visibility of the GitHub repository"
}

variable "template_owner" {
  type        = string
  default     = "template-owner"
  description = "Owner of the template repository"
}

variable "template_repo" {
  type        = string
  default     = "github-repo"
  description = "Name of the template repository"
}

variable "use_template" {
  type        = bool
  description = "Flag to indicate whether to create a repo based on a Template Repository"
  default     = false
}

variable "repo_owner" {
  type        = string
  default     = null
  description = "Username of the GitHub user who will be set as the owner/admin of the repository. If not set, no collaborator will be added."
}
