########################################
# CONTROL PLANE OUTPUTS
########################################

output "control_plane_public_ip" {
  value = aws_instance.control_plane.public_ip
}

output "control_plane_private_ip" {
  value = aws_instance.control_plane.private_ip
}

########################################
# WORKER OUTPUTS
########################################


output "worker_private_ips" {
  value = aws_instance.worker[*].private_ip
}