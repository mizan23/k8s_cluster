output "key_name" {
  value = aws_key_pair.k8s_key.key_name
}

output "private_key_path" {
  value = local_file.private_key.filename
}

output "private_key_pem" {
  value     = tls_private_key.generated.private_key_pem
  sensitive = true
}