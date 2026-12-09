# ==============================================================================
# Algions Platform — Azure Input Variables
# ==============================================================================

variable "app_name" {
  description = "Application identifier prefix for Azure resources"
  type        = string
  default     = "algions"
}

variable "environment" {
  description = "Deployment environment (staging or production)"
  type        = string
  default     = "staging"
}

variable "location" {
  description = "Primary Azure region (indiasouthcentral selected per Azure for Students allowed-locations policy)"
  type        = string
  default     = "indiasouthcentral"
}

variable "vnet_cidr" {
  description = "Address space for the Azure Virtual Network"
  type        = string
  default     = "10.20.0.0/16"
}

variable "subnet_cidr" {
  description = "Address prefix for the application subnet"
  type        = string
  default     = "10.20.1.0/24"
}

variable "vm_size" {
  description = "Low-cost Azure VM SKU (adjust based on regional quota/availability)"
  type        = string
  default     = "Standard_B1ms"
}

variable "admin_username" {
  description = "Linux VM administrator username (SSH key auth only)"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key for VM authentication"
  type        = string
  default     = "~/.ssh/algions_azure_ed25519.pub"
}

variable "allowed_ssh_cidrs" {
  description = "Restricted CIDR blocks allowed for SSH (port 22) administration"
  type        = list(string)
  default     = ["127.0.0.1/32"]
}

variable "allowed_http_cidrs" {
  description = "CIDR blocks permitted to access HTTP (port 80)"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days (minimum 30 for PerGB2018)"
  type        = number
  default     = 30
}

variable "log_daily_quota_gb" {
  description = "Daily ingestion cap (GB) for Log Analytics to prevent unexpected costs"
  type        = number
  default     = 0.5
}

variable "alert_email" {
  description = "Optional email address for Azure Monitor Action Group notifications"
  type        = string
  default     = ""
}

variable "enable_sentinel" {
  description = "Optional toggle to onboard Microsoft Sentinel onto Log Analytics"
  type        = bool
  default     = false
}

variable "enable_ama" {
  description = "Install Azure Monitor Linux Agent and associate Data Collection Rule"
  type        = bool
  default     = true
}

variable "enable_managed_identity" {
  description = "Attach System-Assigned Managed Identity (disable if Entra ID tenant directory object quota is exceeded)"
  type        = bool
  default     = false
}

variable "scheduled_query_location" {
  description = "Allowed Azure region supporting microsoft.insights/scheduledqueryrules"
  type        = string
  default     = "malaysiawest"
}

variable "tags" {
  description = "Common resource tags for governance and cost tracking"
  type        = map(string)
  default = {
    Project     = "Algions-MultiCloud"
    Application = "algions-ecommerce"
    ManagedBy   = "Terraform"
    Owner       = "Areeb-Ali"
    CostCenter  = "Placement-Demo-LowCost"
  }
}
