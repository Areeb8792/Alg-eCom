# ==============================================================================
# Algions Platform — CloudWatch Observability & SNS Alerting
# Monitors CPU utilization, EC2 system/instance status checks, and logs.
# Bounded retention avoids uncontrolled cloud monitoring costs.
# ==============================================================================

# Centralized CloudWatch Log Group for Application & Docker Containers
resource "aws_cloudwatch_log_group" "app_logs" {
  name              = "/algions/${var.environment}/containers"
  retention_in_days = var.log_retention_days

  tags = {
    Name        = "${var.app_name}-${var.environment}-logs"
    Environment = var.environment
  }
}

# SNS Topic for Infrastructure Alerts
resource "aws_sns_topic" "alerts" {
  name = "${var.app_name}-${var.environment}-alerts"

  tags = {
    Name        = "${var.app_name}-${var.environment}-alerts"
    Environment = var.environment
  }
}

# Optional Email Subscription (Only created if alert_email is supplied)
resource "aws_sns_topic_subscription" "email_alert" {
  count     = var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Metric Alarm: High CPU Utilization (> 80% for 10 minutes)
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count               = var.enable_alarms ? 1 : 0
  alarm_name          = "${var.app_name}-${var.environment}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Triggers when EC2 CPU utilization exceeds 80% over 10 consecutive minutes."
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    InstanceId = aws_instance.app_server.id
  }
}

# Metric Alarm: EC2 Status Check Failure (Triggers when hypervisor or OS check fails)
resource "aws_cloudwatch_metric_alarm" "status_check" {
  count               = var.enable_alarms ? 1 : 0
  alarm_name          = "${var.app_name}-${var.environment}-status-check-failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_description   = "Triggers when either EC2 system or instance status check fails."
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    InstanceId = aws_instance.app_server.id
  }
}
