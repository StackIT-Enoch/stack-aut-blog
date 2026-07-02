resource "aws_security_group" "efs-sg" {
  name        = "tf-${local.RUNNER}-${local.ORGANIZATION}-efs-sg"
  description = "Allow NFS from app instances"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = var.security_group_ids
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-efs-sg"
  }
}

resource "aws_efs_file_system" "code-fs" {
  creation_token = "tf-${local.RUNNER}-code-fs"

  tags = {
    Name = "tf-${local.RUNNER}-app_code-fs"
  }
}

resource "aws_efs_mount_target" "code-fs-mt" {
  for_each = toset(var.subnet_ids)

  file_system_id  = aws_efs_file_system.code-fs.id
  subnet_id       = each.value
  security_groups = [aws_security_group.efs-sg.id]
}

resource "aws_lb_target_group" "tf-tg" {
  name     = "tf-${local.RUNNER}-${local.ORGANIZATION}-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200,302"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 3
    unhealthy_threshold = 2
  }

  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-tg"
  }
}

resource "aws_lb" "tf-lb" {
  name               = "tf-${local.RUNNER}-${local.ORGANIZATION}-lb"
  internal           = false
  load_balancer_type = "application"
  ip_address_type    = "ipv4"
  security_groups    = var.security_group_ids
  subnets            = var.subnet_ids

  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-lb"
  }
}

resource "aws_lb_listener" "tf-lb-lsnr" {
  load_balancer_arn = aws_lb.tf-lb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tf-tg.arn
  }

  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-lb-listener"
  }
}

resource "aws_autoscaling_group" "tf-asg" {
  depends_on = [aws_db_instance.blog]

  name                      = "tf-${local.RUNNER}-${local.ORGANIZATION}-asg"
  max_size                  = 3
  min_size                  = 1
  health_check_type         = "ELB"
  health_check_grace_period = 700
  desired_capacity          = 1
  force_delete              = true
  vpc_zone_identifier       = var.subnet_ids
  target_group_arns         = [aws_lb_target_group.tf-tg.arn]

  instance_refresh {
    strategy = "Rolling"
    preferences {
      auto_rollback          = true
      instance_warmup        = 700
      min_healthy_percentage = 50
    }
  }

  launch_template {
    id      = aws_launch_template.tf-lt.id
    version = aws_launch_template.tf-lt.latest_version
  }

  tag {
    key                 = "Name"
    value               = "tf-${local.RUNNER}-${local.ORGANIZATION}-instance"
    propagate_at_launch = true
  }
}

resource "aws_autoscaling_policy" "cpu_target_tracking" {
  name                   = "cpu-target-policy"
  autoscaling_group_name = aws_autoscaling_group.tf-asg.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 80.0
  }
}