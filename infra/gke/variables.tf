# ID of the GCP project where the cluster will be created
variable "project_id" {
  description = "GCP project ID"
  type        = string
}

# Region for the GKE cluster (must match a real GCP region)
variable "region" {
  description = "GCP region where the GKE cluster will run"
  type        = string
  default     = "europe-west1"
}

# VPC network name to attach the cluster to
# Can be "default" or a custom VPC you manage separately
variable "vpc_name" {
  description = "VPC network name used by the GKE cluster"
  type        = string
  default     = "default"
}
