output "blog_url" {
  description = "Public URL for the blog"
  value       = "http://${aws_route53_record.blog-subdomain.name}"
}

output "instance_ips" {
  description = "Public IP for the blog instance"
  value       = [data.aws_instances.asg_nodes.public_ips]
}