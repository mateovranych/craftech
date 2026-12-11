variable "region" {
  description = "Región de AWS. La cuenta de la demo solo permite us-east-2 (política de la organización)."
  type        = string
  default     = "us-east-2"
}

variable "name" {
  description = "Prefijo para nombrar los recursos"
  type        = string
  default     = "craftech"
}

variable "kubernetes_version" {
  description = "Versión de Kubernetes del cluster EKS"
  type        = string
  default     = "1.35"
}

variable "node_instance_type" {
  description = "Tipo de instancia de los nodos. El plan gratuito de AWS solo permite tipos 'free tier eligible' (por ejemplo c7i-flex.large o m7i-flex.large)."
  type        = string
  default     = "c7i-flex.large"
}

variable "node_count" {
  description = "Cantidad de nodos"
  type        = number
  default     = 1
}

variable "monthly_budget_usd" {
  description = "Presupuesto mensual que dispara las alertas"
  type        = number
  default     = 30
}

variable "alert_email" {
  description = "Mail para las alertas de presupuesto (vacío = no se crea el presupuesto)"
  type        = string
  default     = ""
}
