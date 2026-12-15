provider "azurerm" {
  subscription_id = var.test_context.fixtures.aks.subscription_id
  tenant_id       = var.test_context.fixtures.azure.entra_tenant_id

  features {}
}

provider "azuread" {
  tenant_id = var.test_context.fixtures.azure.entra_tenant_id
}

provider "kubernetes" {
  host                   = data.azurerm_kubernetes_cluster.aks.kube_admin_config[0].host
  cluster_ca_certificate = base64decode(data.azurerm_kubernetes_cluster.aks.kube_admin_config[0].cluster_ca_certificate)
  client_certificate     = base64decode(data.azurerm_kubernetes_cluster.aks.kube_admin_config[0].client_certificate)
  client_key             = base64decode(data.azurerm_kubernetes_cluster.aks.kube_admin_config[0].client_key)
}
