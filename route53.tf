data "aws_route53_zone" "root-domain" {
  provider = aws.domain_account

  name         = "stack-enoch.com"
  private_zone = false
}

resource "aws_route53_record" "blog-subdomain" {
  provider = aws.domain_account

  zone_id = data.aws_route53_zone.root-domain.id
  name    = "blog.stack-enoch.com"
  type    = "CNAME"
  ttl     = "30"

  records = [aws_lb.tf-lb.dns_name]
}