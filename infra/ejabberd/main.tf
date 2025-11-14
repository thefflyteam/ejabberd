terraform {
  required_providers {
    # Helm provider to install/upgrade charts onto the cluster
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.12"
    }

    # Kubernetes provider to talk directly to the cluster API if needed
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.28"
    }

    # Google provider is assumed to be already configured in a root module,
    # or you can re-declare it here similarly to infra/gke/main.tf
  }
}

# This data source fetches current auth info for the Google account running Terraform
# so we can use its access token to talk to the GKE API.
data "google_client_config" "default" {}

# Configure the Kubernetes provider to talk to the GKE cluster created earlier.
# This usually lives in the same root module as your cluster or is passed via outputs.
provider "kubernetes" {
  host = google_container_cluster.xmpp.endpoint

  # The token used to authenticate to the cluster
  token = data.google_client_config.default.access_token

  # Cluster CA certificate (needs to be base64-decoded)
  cluster_ca_certificate = base64decode(
    google_container_cluster.xmpp.master_auth[0].cluster_ca_certificate
  )
}

# Configure the Helm provider to use the same Kubernetes connection as above
provider "helm" {
  kubernetes {
    host = google_container_cluster.xmpp.endpoint

    token = data.google_client_config.default.access_token

    cluster_ca_certificate = base64decode(
      google_container_cluster.xmpp.master_auth[0].cluster_ca_certificate
    )
  }
}

# Helm release that installs ejabberd into the cluster
resource "helm_release" "ejabberd" {
  # Name of the Helm release (appears in `helm ls` and in Kubernetes labels)
  name      = "ejabberd"

  # Namespace where ejabberd resources will be created
  namespace = "ejabberd"

  # Helm repository URL where the ejabberd chart is hosted
  repository = "https://sando38.github.io/helm-ejabberd"

  # Name of the chart inside that repository
  chart = "ejabberd"

  # Specific version of the chart (pin this so upgrades are controlled)
  version = "0.9.1"

  # Optional: ensure the namespace exists before installing
  create_namespace = true

  # Helm values file to configure replicas, ports, TLS, modules, etc.
  # Path is relative to this Terraform module.
  values = [
    file("${path.module}/../../k8s/values-ejabberd-prod.yaml")
  ]

  # Optional: wait for all resources to become ready before finishing apply
  # (can be useful for CI)
  timeout = 600
  wait    = true

  # Optional: automatic upgrade strategy in case of changes, etc.
  # You can add "force_update = true" if you want Helm to re-create resources
}
