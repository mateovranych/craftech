output "region" {
  value = var.region
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "ecr_backend" {
  value = aws_ecr_repository.app["backend"].repository_url
}

output "ecr_frontend" {
  value = aws_ecr_repository.app["frontend"].repository_url
}

output "db_host" {
  value = module.rds.db_instance_address
}

output "db_user" {
  value = nonsensitive(module.rds.db_instance_username)
}

output "db_name" {
  value = module.rds.db_instance_name
}

output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
