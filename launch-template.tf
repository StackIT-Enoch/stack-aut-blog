resource "aws_launch_template" "tf-lt" {
  name_prefix   = "tf-${local.RUNNER}-${local.ORGANIZATION}-lt"
  description   = "Terraform launch template for AL2023 instance"
  image_id      = data.aws_ssm_parameter.al2023_ami.value
  instance_type = "t2.micro"
  key_name      = "dev-servers"

  # block devices
  # block_device_mappings {
  #   device_name = "/dev/xvda"
  #   ebs {
  #     delete_on_termination = true
  #     encrypted             = false
  #     iops                  = 3000
  #     throughput            = 125
  #     volume_type           = "gp3"
  #     volume_size           = 10
  #   }
  # }

  # block_device_mappings {
  #   device_name = "/dev/sdb"
  #   ebs {
  #     delete_on_termination = true
  #     encrypted             = false
  #     iops                  = 3000
  #     throughput            = 125
  #     volume_type           = "gp3"
  #     volume_size           = 8

  #   }
  # }

  # block_device_mappings {
  #   device_name = "/dev/sdc"
  #   ebs {
  #     delete_on_termination = true
  #     encrypted             = false
  #     iops                  = 3000
  #     throughput            = 125
  #     volume_type           = "gp3"
  #     volume_size           = 8
  #   }
  # }

  # block_device_mappings {
  #   device_name = "/dev/sdd"
  #   ebs {
  #     delete_on_termination = true
  #     encrypted             = false
  #     iops                  = 3000
  #     throughput            = 125
  #     volume_type           = "gp3"
  #     volume_size           = 8
  #   }
  # }

  # block_device_mappings {
  #   device_name = "/dev/sde"
  #   ebs {
  #     delete_on_termination = true
  #     encrypted             = false
  #     iops                  = 3000
  #     throughput            = 125
  #     volume_type           = "gp3"
  #     volume_size           = 8
  #   }
  # }
  #

  iam_instance_profile {
    arn = local.INSTANCE_ROLE
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = var.security_group_ids
  }

  user_data = base64encode(<<-EOT
    #!/bin/bash
    export database_endpoint='${aws_db_instance.blog.endpoint}'
    export database_name='${aws_db_instance.blog.db_name}'
    export database_user='${aws_db_instance.blog.username}'
    export database_pass='${data.aws_ssm_parameter.password.value}'
    export lb_dns_name='${aws_lb.tf-lb.dns_name}'
    export file_system_id='${aws_efs_file_system.code-fs.id}'
    export GIT_REPO_BRANCH='${local.GIT_REPO_BRANCH}'
    export GIT_REPO='${local.GIT_REPO}'
    ${file("${path.module}/scripts/user-data.sh")}
    EOT
  )
  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-instance"
  }
}