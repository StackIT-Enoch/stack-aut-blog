data "aws_db_snapshot" "blog" {
  db_snapshot_identifier = "blog-snapshot-has-user"
  most_recent            = true
}

resource "aws_db_subnet_group" "blog_subnets" {
  name       = "tf-${local.RUNNER}-${local.ORGANIZATION}-subnet-group"
  subnet_ids = [aws_subnet.private-subnet-a.id, aws_subnet.private-subnet-b.id]

  tags = {
    Name = "tf-${local.RUNNER}-${local.ORGANIZATION}-subnet-group"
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
  vpc_security_group_ids = [aws_security_group.db-sg.id]
  availability_zone      = "${var.AWS_REGION}a"
  publicly_accessible    = false
  multi_az               = false
  skip_final_snapshot    = true
}