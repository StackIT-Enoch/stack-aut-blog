data "aws_db_snapshot" "blog" {
  db_snapshot_identifier = "blog-snapshot"
  most_recent            = true
}

resource "aws_db_subnet_group" "blog_subnets" {
  name       = "tf-blog-${local.RUNNER}-${local.ORGANIZATION}-subnet-group"
  subnet_ids = var.subnet_ids

  tags = {
    Name = "tf-blog-${local.RUNNER}-${local.ORGANIZATION}-subnet-group"
  }
}

resource "aws_db_instance" "blog" {
  allocated_storage      = 20
  engine                 = "mysql"
  engine_version         = "8.4.8"
  instance_class         = "db.t4g.micro"
  db_subnet_group_name   = aws_db_subnet_group.blog_subnets.name
  identifier             = "blog-restored"
  snapshot_identifier    = data.aws_db_snapshot.blog.id
  vpc_security_group_ids = var.db_security_group_ids
  skip_final_snapshot    = true
}