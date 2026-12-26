resource "azurerm_resource_group" "lab" {
  name     = "rg-devsecops-cac"
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "lab" {
  name                = "vnet-devsecops-cac"
  location            = local.location
  resource_group_name = azurerm_resource_group.lab.name
  address_space       = ["10.10.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.lab.name
  address_prefixes     = ["10.10.1.0/24"]
}

resource "azurerm_network_security_group" "aks" {
  name                = "nsg-aks-cac"
  location            = local.location
  resource_group_name = azurerm_resource_group.lab.name
  tags                = local.tags
}

resource "azurerm_subnet_network_security_group_association" "aks" {
  subnet_id                 = azurerm_subnet.aks.id
  network_security_group_id = azurerm_network_security_group.aks.id
}

resource "azurerm_user_assigned_identity" "aks" {
  name                = "id-aks-devsecops"
  location            = local.location
  resource_group_name = azurerm_resource_group.lab.name
  tags                = local.tags
}

resource "azurerm_role_assignment" "network" {
  scope                = azurerm_subnet.aks.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}
resource "azurerm_role_assignment" "nsg" {
  scope                = azurerm_network_security_group.aks.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

resource "azurerm_container_registry" "lab" {
  name                          = var.acr_name
  resource_group_name           = azurerm_resource_group.lab.name
  location                      = local.location
  sku                           = "Basic"
  admin_enabled                 = false
  public_network_access_enabled = true
  tags                          = local.tags
}

resource "azurerm_kubernetes_cluster" "lab" {
  name                              = "aks-devsecops-cac"
  location                          = local.location
  resource_group_name               = azurerm_resource_group.lab.name
  dns_prefix                        = "aks-devsecops-cac"
  sku_tier                          = "Free"
  node_resource_group               = "rg-devsecops-cac-nodes"
  local_account_disabled            = true
  private_cluster_enabled           = false
  role_based_access_control_enabled = true
  default_node_pool {
    name            = "system"
    vm_size         = var.node_vm_size
    node_count      = var.node_count
    vnet_subnet_id  = azurerm_subnet.aks.id
    max_pods        = 30
    os_disk_size_gb = 64
    os_disk_type    = "Managed"
    type            = "VirtualMachineScaleSets"
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aks.id]
  }
  azure_active_directory_role_based_access_control {
    azure_rbac_enabled = true
  }
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_data_plane  = "cilium"
    network_policy      = "cilium"
    load_balancer_sku   = "standard"
    outbound_type       = "loadBalancer"
    pod_cidr            = "10.244.0.0/16"
    service_cidr        = "10.20.0.0/16"
    dns_service_ip      = "10.20.0.10"
  }
  tags       = local.tags
  depends_on = [azurerm_role_assignment.network, azurerm_role_assignment.nsg, azurerm_subnet_network_security_group_association.aks]
}

resource "azurerm_role_assignment" "pull" {
  scope                = azurerm_container_registry.lab.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.lab.kubelet_identity[0].object_id
}

resource "azurerm_role_assignment" "push" {
  scope                = azurerm_container_registry.lab.id
  role_definition_name = "AcrPush"
  principal_id         = var.deploy_principal_id
}

resource "azurerm_role_assignment" "cluster_user" {
  for_each             = toset([var.deploy_principal_id, var.infra_principal_id, var.operator_object_id])
  scope                = azurerm_kubernetes_cluster.lab.id
  role_definition_name = "Azure Kubernetes Service Cluster User Role"
  principal_id         = each.value
}

resource "azurerm_role_assignment" "operator" {
  for_each             = toset([var.infra_principal_id, var.operator_object_id])
  scope                = azurerm_kubernetes_cluster.lab.id
  role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
  principal_id         = each.value
}

resource "azurerm_role_assignment" "namespace_deploy" {
  for_each             = toset(["dev", "stage"])
  scope                = "${azurerm_kubernetes_cluster.lab.id}/namespaces/${each.value}"
  role_definition_name = "Azure Kubernetes Service RBAC Admin"
  principal_id         = var.deploy_principal_id
}

resource "azurerm_role_assignment" "acr_read" {
  scope                = azurerm_container_registry.lab.id
  role_definition_name = "Reader"
  principal_id         = var.deploy_principal_id
}
