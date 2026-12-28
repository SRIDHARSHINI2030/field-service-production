output "kubeconfig" {
  value = "${path.root}/${var.name}.kubeconfig"
}

output "address" {
  value = "http://localhost:${var.port}"
}
