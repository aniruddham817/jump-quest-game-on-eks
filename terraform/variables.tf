variable "aws_region" {
  description = "AWS region for the cluster"
  type        = string
  default     = "ap-south-1"
}

variable "name_prefix" {
  description = "Prefix applied to every resource name"
  type        = string
  default     = "jump-quest"
}

variable "kubernetes_version" {
  description = "EKS control plane version"
  type        = string
  default     = "1.30"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.30.0.0/16"
}

variable "node_instance_type" {
  description = "EC2 instance type for worker nodes (the game is tiny)"
  type        = string
  default     = "t3.small"
}

variable "node_count" {
  description = "Number of worker nodes to run"
  type        = number
  default     = 2
}
