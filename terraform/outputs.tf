output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.game.name
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint of the EKS cluster"
  value       = aws_eks_cluster.game.endpoint
}

output "aws_region" {
  description = "Region the cluster was created in"
  value       = var.aws_region
}

output "configure_kubectl" {
  description = "Run this to point kubectl at the new cluster"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${aws_eks_cluster.game.name}"
}
