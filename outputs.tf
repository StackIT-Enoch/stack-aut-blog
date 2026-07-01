output "blog_url" {
  description = "Public URL for the blog"
  value       = "http://${aws_route53_record.blog-subdomain.name}"
}
