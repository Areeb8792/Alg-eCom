# ==============================================================================
# Algions Platform — Azure Resource Group & Deterministic Suffix
# ==============================================================================

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

locals {
  name_prefix = "${var.app_name}-${var.environment}"
  common_tags = merge(var.tags, {
    Environment = var.environment
    Region      = var.location
  })
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}-az"
  location = var.location
  tags     = local.common_tags
}
