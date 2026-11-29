# ==============================================================================
# Algions Platform — AWS Secrets Manager Container
# Manages encrypted credential container for application runtime, database,
# JWT secret, and SMTP configuration.
# Confidential secret values are NOT hardcoded in Terraform or stored in state.
# They are initialized via the interactive script `scripts/init-aws-secrets.sh`.
# ==============================================================================

resource "aws_secretsmanager_secret" "app_secrets" {
  name                    = "${var.app_name}/${var.environment}/credentials"
  description             = "Production application runtime and database credentials for Algions E-Commerce"
  recovery_window_in_days = 0 # Enables immediate purge upon destroy for clean testing workflows

  tags = {
    Name        = "${var.app_name}-${var.environment}-credentials"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
