# ==============================================================================
# Algions Platform — Azure Terraform Outputs
# ==============================================================================

output "resource_group_name" {
  description = "Provisioned Azure Resource Group name"
  value       = azurerm_resource_group.main.name
}

output "location" {
  description = "Azure region where resources are deployed"
  value       = azurerm_resource_group.main.location
}

output "vm_name" {
  description = "Azure Linux VM name"
  value       = azurerm_linux_virtual_machine.app.name
}

output "vm_id" {
  description = "Azure Linux VM resource ID"
  value       = azurerm_linux_virtual_machine.app.id
}

output "vm_public_ip" {
  description = "Public IP address of the Azure application VM"
  value       = azurerm_public_ip.app.ip_address
}

output "vm_private_ip" {
  description = "Private IP address of the Azure application VM"
  value       = azurerm_network_interface.app.private_ip_address
}

output "vm_principal_id" {
  description = "System-assigned managed identity principal ID (if enabled)"
  value       = try(azurerm_linux_virtual_machine.app.identity[0].principal_id, null)
}

output "storage_account_name" {
  description = "Azure Storage Account name for private backups"
  value       = azurerm_storage_account.backups.name
}

output "storage_container_name" {
  description = "Private Blob container name"
  value       = azurerm_storage_container.backups.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace customer ID (GUID for KQL CLI queries)"
  value       = azurerm_log_analytics_workspace.main.workspace_id
}

output "log_analytics_workspace_resource_id" {
  description = "Log Analytics Workspace ARM resource ID"
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Log Analytics Workspace name"
  value       = azurerm_log_analytics_workspace.main.name
}

output "vnet_id" {
  description = "Azure Virtual Network resource ID"
  value       = azurerm_virtual_network.main.id
}

output "nsg_id" {
  description = "Network Security Group resource ID"
  value       = azurerm_network_security_group.app.id
}
