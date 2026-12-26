variable "acr_name" {
  type        = string
  description = "Globally unique ACR name (5–50 lowercase letters and numbers)."
  validation {
    condition     = can(regex("^[a-z0-9]{5,50}$", var.acr_name))
    error_message = "Use 5–50 lowercase letters or digits."
  }
}
variable "deploy_principal_id" {
  type        = string
  description = "Object ID of deployment service principal, not application/client ID."
}
variable "infra_principal_id" {
  type        = string
  description = "Object ID of infrastructure service principal."
}
variable "operator_object_id" {
  type        = string
  description = "Object ID of the lab operator (human user)."
}
variable "node_count" {
  type        = number
  default     = 1
  description = "One lab node if supported; use 2 if the regional AKS API requires it."
  validation {
    condition     = contains([1, 2], var.node_count)
    error_message = "Lab supports one or two nodes."
  }
}
variable "node_vm_size" {
  type    = string
  default = "Standard_D4as_v5"
}
locals {
  location = "canadacentral"
  tags = {
    project     = "azure-devsecops-task-manager"
    environment = "lab"
    lifecycle   = "on-demand"
  }
}
