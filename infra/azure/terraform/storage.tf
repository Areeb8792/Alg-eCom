# ==============================================================================
# Algions Platform — Azure Storage Account, Private Container & Least-Privilege RBAC
# ==============================================================================

resource "azurerm_storage_account" "backups" {
  name                            = "stalgions${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  public_network_access_enabled   = true
  tags                            = local.common_tags

  blob_properties {
    delete_retention_policy {
      days = 7
    }
  }
}

resource "azurerm_storage_container" "backups" {
  name                  = "algions-backups"
  storage_account_id    = azurerm_storage_account.backups.id
  container_access_type = "private"
}

# Least-privilege RBAC: Grant VM Managed Identity Blob Data Contributor on the backups container only
resource "azurerm_role_assignment" "vm_backup_blob_contributor" {
  count                = var.enable_managed_identity ? 1 : 0
  scope                = azurerm_storage_container.backups.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_virtual_machine.app.identity[0].principal_id
}
