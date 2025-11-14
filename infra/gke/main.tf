terraform {
  # Required Terraform version and providers
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"   # Use Google provider v6.x
    }
  }
}

# Configure the Google provider; project and region come from variables
provider "google" {
  project = var.project_id
  region  = var.region
}

# This resource defines the GKE cluster itself
resource "google_container_cluster" "xmpp" {
  # Name of the cluster that will appear in GCP
  name     = "xmpp-gke"

  # Regional cluster location (e.g. "europe-west1")
  # A regional cluster automatically spreads control plane across zones in this region
  location = var.region

  # VPC network to attach the cluster to (can be "default" or a custom VPC)
  network  = var.vpc_name

  deletion_protection = false

  # We remove the default node pool because we want to control node pools explicitly below
  remove_default_node_pool = true

  # This is required by the API but not used when remove_default_node_pool = true
  initial_node_count = 1

  # Use a release channel so upgrades are managed by GKE
  release_channel {
    # "REGULAR" is a good balance between stability and reasonably fresh versions
    channel = "REGULAR"
  }

  # Enable VPC-native (alias) IPs for pods and services
  ip_allocation_policy {}

  # List of zones in the region where the nodes can run (for HA across zones)
  node_locations = [
    "${var.region}-b",
    "${var.region}-c",
    "${var.region}-d"
  ]
}

# This resource defines a managed node pool attached to the cluster above
resource "google_container_node_pool" "xmpp_pool" {
  # Name of the node pool
  name = "xmpp-node-pool"

  # Attach to the cluster defined above
  cluster  = google_container_cluster.xmpp.name
  location = google_container_cluster.xmpp.location

  # Start with 3 nodes (one per zone, ideally)
  node_count = 3

  # Enable cluster autoscaling for this node pool
  autoscaling {
    # Minimum number of nodes; we want at least 3 for HA
    min_node_count = 3

    # Maximum number of nodes that autoscaler can add under load
    max_node_count = 10
  }

  # Node configuration for all nodes in this pool
  node_config {
    # Machine size for each node (vCPUs + RAM)
    machine_type = "e2-standard-4"

    # OAuth scopes define what GCP APIs nodes can call directly
    oauth_scopes = [
      # Allow nodes to call any GCP API (simple, but you can restrict further)
      "https://www.googleapis.com/auth/cloud-platform",
    ]

    # Optional labels that will appear on the nodes
    labels = {
      "app" = "ejabberd"     # Can be used for scheduling or inventory
    }
  }
}
