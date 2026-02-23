variable "public_subnet_id" {}
variable "private_subnet_id" {}
variable "security_group_id" {}
variable "key_name" {}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

############################
# CONTROL PLANE
############################

resource "aws_instance" "control_plane" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.medium"
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  key_name                    = var.key_name
  associate_public_ip_address = true

  user_data = file("${path.module}/control-plane.sh")

  tags = {
    Name = "k8s-control-plane"
  }
}

############################
# WORKERS
############################

resource "aws_instance" "worker" {
  count                       = 2
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.small"
  subnet_id                   = var.private_subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  key_name                    = var.key_name
  associate_public_ip_address = false

  user_data = templatefile("${path.module}/worker.sh", {
    control_plane_private_ip = aws_instance.control_plane.private_ip
  })

  depends_on = [aws_instance.control_plane]

  tags = {
    Name = "k8s-worker-${count.index + 1}"
  }
}