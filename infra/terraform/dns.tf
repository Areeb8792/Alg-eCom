# ==============================================================================
# Algions Platform — Optional Route 53 DNS Integration
# Conditionally provisions an A record if domain_name and route53_zone_id are set.
# ==============================================================================

resource "aws_route53_record" "app" {
  count   = var.domain_name != "" && var.route53_zone_id != "" ? 1 : 0
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"
  ttl     = 300
  records = [aws_eip.app_eip.public_ip]
}
