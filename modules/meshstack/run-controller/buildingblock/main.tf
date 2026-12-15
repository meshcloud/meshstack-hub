data "meshstack_instance" "this" {}

locals {
  name         = "run-controller"
  display_name = "${var.project_identifier} run-controller"
  labels       = { app = local.name }

  cache_name   = "${local.name}-cache"
  cache_labels = { app = local.cache_name }
  cache_port   = 8080

  runner_config = {
    uuid = meshstack_building_block_runner.this.metadata.uuid
    meshstack = {
      endpoint = data.meshstack_instance.this.endpoint
    }
    crypto     = { privateKeys = [tls_private_key.this.private_key_pem_pkcs8] }
    dispatcher = { forTypes = ["ALL"] }
    k8s = {
      namespace = var.namespace
      jobSpecTemplates = {
        ALL = {
          spec = {
            template = {
              spec = {
                containers = [{ name = "runner", image = var.job_image }]
              }
            }
          }
        }
      }
    }
  }

  # The revision must be a number, so the first 48 bits of the hash stand in for it.
  runner_config_revision = parseint(substr(nonsensitive(sha256(jsonencode([local.runner_config, var.runner_api_key_version]))), 0, 12), 16)
}

resource "tls_private_key" "this" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "meshstack_building_block_runner" "this" {
  metadata = {
    owned_by_workspace = var.workspace_identifier
  }
  spec = {
    display_name        = local.display_name
    implementation_type = "ALL"
    public_key          = tls_private_key.this.public_key_pem
    restriction         = "PRIVATE"
  }
}

resource "kubernetes_service_account_v1" "this" {
  metadata {
    name      = local.name
    namespace = var.namespace
  }
}

resource "kubernetes_role_v1" "this" {
  metadata {
    name      = local.name
    namespace = var.namespace
  }

  rule {
    api_groups = ["batch"]
    resources  = ["jobs"]
    verbs      = ["get", "list", "watch", "create", "patch"]
  }

  rule {
    api_groups = [""]
    resources  = ["secrets"]
    verbs      = ["get", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = [""]
    resources  = ["serviceaccounts"]
    verbs      = ["create", "patch"]
  }

  # The run-controller reads the usage record from the termination message of each Job's pod.
  rule {
    api_groups = [""]
    resources  = ["pods"]
    verbs      = ["get", "list", "watch"]
  }
}

resource "kubernetes_role_binding_v1" "this" {
  metadata {
    name      = local.name
    namespace = var.namespace
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.this.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.this.metadata[0].name
    namespace = var.namespace
  }
}

resource "kubernetes_secret_v1" "this" {
  metadata {
    name      = local.name
    namespace = var.namespace
  }

  data_wo = {
    "runner-config.yml" = yamlencode(merge(local.runner_config, {
      meshstack = merge(local.runner_config.meshstack, {
        apiKey = { clientId = var.runner_api_key.client_id, clientSecret = var.runner_api_key.client_secret }
      })
    }))
  }
  data_wo_revision = local.runner_config_revision
}

resource "kubernetes_deployment_v1" "this" {
  metadata {
    name      = local.name
    namespace = var.namespace
  }

  spec {
    replicas = 1

    strategy {
      type = "Recreate"
    }

    selector {
      match_labels = local.labels
    }

    template {
      metadata {
        labels = local.labels
        annotations = {
          # subPath mounts never see a changed Secret, so a change has to restart the pod.
          "checksum/secret" = local.runner_config_revision
        }
      }

      spec {
        service_account_name = kubernetes_service_account_v1.this.metadata[0].name

        security_context {
          fs_group = 2000
        }

        container {
          name  = local.name
          image = var.image

          dynamic "env" {
            for_each = var.cache_enabled ? [1] : []
            content {
              name  = "RUNNER_TF_CACHE_ENDPOINT"
              value = "http://${local.cache_name}:${local.cache_port}"
            }
          }

          volume_mount {
            name       = "config"
            mount_path = "/app/runner-config.yml"
            sub_path   = "runner-config.yml"
            read_only  = true
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = 2112
            }
          }

          readiness_probe {
            http_get {
              path = "/healthz"
              port = 2112
            }
          }
        }

        volume {
          name = "config"
          secret {
            secret_name  = kubernetes_secret_v1.this.metadata[0].name
            default_mode = "0440"
          }
        }
      }
    }
  }

  depends_on = [kubernetes_role_binding_v1.this]
}

resource "kubernetes_persistent_volume_claim_v1" "cache" {
  lifecycle {
    enabled = var.cache_enabled
  }

  metadata {
    name      = local.cache_name
    namespace = var.namespace
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = var.cache_storage_class
    resources {
      requests = {
        storage = "${var.cache_storage_gib}Gi"
      }
    }
  }

  # A storage class with WaitForFirstConsumer binds the claim only once the Deployment's pod exists.
  wait_until_bound = false
}

resource "kubernetes_deployment_v1" "cache" {
  lifecycle {
    enabled = var.cache_enabled
  }

  metadata {
    name      = local.cache_name
    namespace = var.namespace
  }

  spec {
    replicas = 1

    # The ReadWriteOnce volume admits one pod at a time.
    strategy {
      type = "Recreate"
    }

    selector {
      match_labels = local.cache_labels
    }

    template {
      metadata {
        labels = local.cache_labels
      }

      spec {
        automount_service_account_token = false

        security_context {
          run_as_user     = 2000
          run_as_group    = 2000
          run_as_non_root = true
          fs_group        = 2000
        }

        container {
          name  = "cache"
          image = var.cache_image

          env {
            # Downloads in progress also take space in the volume.
            name  = "RUNNER_CACHE_MAX_SIZE"
            value = "${floor(var.cache_storage_gib * 0.9)}g"
          }

          port {
            name           = "http"
            container_port = local.cache_port
          }

          volume_mount {
            name       = "cache"
            mount_path = "/cache"
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = local.cache_port
            }
          }

          readiness_probe {
            http_get {
              path = "/healthz"
              port = local.cache_port
            }
          }
        }

        volume {
          name = "cache"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim_v1.cache.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "cache" {
  lifecycle {
    enabled = var.cache_enabled
  }

  metadata {
    name      = local.cache_name
    namespace = var.namespace
  }

  spec {
    selector = local.cache_labels

    port {
      name        = "http"
      port        = local.cache_port
      target_port = local.cache_port
    }
  }
}
