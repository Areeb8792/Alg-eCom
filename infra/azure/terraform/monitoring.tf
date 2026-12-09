# ==============================================================================
# Algions Platform — Azure Monitor, Log Analytics, DCR, AMA & Alerts
# Minimal ingestion & retention to control cost while capturing security/health logs.
# ==============================================================================

resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${local.name_prefix}-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  daily_quota_gb      = var.log_daily_quota_gb
  tags                = local.common_tags
}

resource "azurerm_sentinel_log_analytics_workspace_onboarding" "main" {
  count        = var.enable_sentinel ? 1 : 0
  workspace_id = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_monitor_action_group" "ops" {
  name                = "ag-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "algionsops"
  tags                = local.common_tags

  dynamic "email_receiver" {
    for_each = var.alert_email != "" ? [var.alert_email] : []
    content {
      name                    = "ops-email"
      email_address           = email_receiver.value
      use_common_alert_schema = true
    }
  }
}

resource "azurerm_monitor_data_collection_rule" "linux" {
  name                = "dcr-${local.name_prefix}-linux"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  kind                = "Linux"
  tags                = local.common_tags

  destinations {
    log_analytics {
      workspace_resource_id = azurerm_log_analytics_workspace.main.id
      name                  = "law-dest"
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog"]
    destinations = ["law-dest"]
  }

  data_flow {
    streams      = ["Microsoft-Perf"]
    destinations = ["law-dest"]
  }

  data_sources {
    syslog {
      facility_names = ["auth", "authpriv", "daemon", "syslog"]
      log_levels     = ["Notice", "Warning", "Error", "Critical", "Alert", "Emergency"]
      name           = "linux-syslog-sec"
      streams        = ["Microsoft-Syslog"]
    }

    performance_counter {
      counter_specifiers = [
        "Processor(*)\\% Processor Time",
        "Memory(*)\\Available MBytes Memory",
        "LogicalDisk(*)\\% Used Space"
      ]
      name                          = "linux-perf-counters"
      sampling_frequency_in_seconds = 60
      streams                       = ["Microsoft-Perf"]
    }
  }
}

resource "azurerm_virtual_machine_extension" "ama" {
  count                      = (var.enable_ama && var.enable_managed_identity) ? 1 : 0
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.app.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true
  tags                       = local.common_tags
}

resource "azurerm_monitor_data_collection_rule_association" "vm_dcr" {
  count                   = (var.enable_ama && var.enable_managed_identity) ? 1 : 0
  name                    = "dcra-${local.name_prefix}-vm"
  target_resource_id      = azurerm_linux_virtual_machine.app.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.linux.id
  depends_on              = [azurerm_virtual_machine_extension.ama]
}

resource "azurerm_monitor_metric_alert" "high_cpu" {
  name                = "alert-${local.name_prefix}-high-cpu"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_linux_virtual_machine.app.id]
  description         = "Alert when Azure VM Percentage CPU exceeds 80% over 10 minutes"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = azurerm_monitor_action_group.ops.id
  }
}

resource "azurerm_monitor_metric_alert" "vm_availability" {
  name                = "alert-${local.name_prefix}-vm-unavailable"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_linux_virtual_machine.app.id]
  description         = "Alert when Azure VM availability drops below 1"
  severity            = 1
  frequency           = "PT5M"
  window_size         = "PT5M"
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "VmAvailabilityMetric"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 1
  }

  action {
    action_group_id = azurerm_monitor_action_group.ops.id
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "ssh_bruteforce" {
  name                  = "alert-${local.name_prefix}-ssh-failures"
  resource_group_name   = azurerm_resource_group.main.name
  location              = var.scheduled_query_location
  evaluation_frequency  = "PT5M"
  window_duration       = "PT5M"
  scopes                = [azurerm_log_analytics_workspace.main.id]
  severity              = 2
  skip_query_validation = true
  description           = "Detects 3 or more failed SSH authentication events within 5 minutes"
  tags                  = local.common_tags

  criteria {
    query                   = <<-KQL
      Syslog
      | where Facility in ("auth", "authpriv")
      | where SyslogMessage has_any ("Failed password", "Invalid user", "authentication failure")
      | summarize FailedCount = count() by Computer, HostIP
    KQL
    time_aggregation_method = "Count"
    threshold               = 3
    operator                = "GreaterThanOrEqual"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.ops.id]
  }
}
