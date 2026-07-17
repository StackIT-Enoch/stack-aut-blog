output "blog_url" {
  description = "Public URL for the blog"
  value       = "https://${trimsuffix(data.aws_route53_zone.root-domain.name, ".")}"
}

output "instance_ips" {
  description = "Private IP for the blog instance"
  value       = [data.aws_instances.asg_nodes.private_ips]
}

output "bastion_ip" {
  description = "Public IP for Bastion"
  value       = aws_instance.bastion.public_ip
}