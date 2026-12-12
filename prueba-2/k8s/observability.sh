#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

for cmd in kubectl helm kind; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Falta instalar '$cmd'." >&2; exit 1; }
done
kind get clusters | grep -qx craftech || { echo "No existe el cluster 'craftech': corré primero k8s/up.sh." >&2; exit 1; }

kubectl config use-context kind-craftech

helm upgrade --install kube-prometheus-stack kube-prometheus-stack --repo https://prometheus-community.github.io/helm-charts --version 96.2.1 -n monitoring --create-namespace -f observability/kube-prometheus-stack.yaml --wait --timeout 10m
helm upgrade --install loki loki --repo https://grafana.github.io/helm-charts --version 7.7.0 -n monitoring -f observability/loki.yaml --wait --timeout 10m
helm upgrade --install alloy alloy --repo https://grafana.github.io/helm-charts --version 1.16.1 -n monitoring -f observability/alloy.yaml --wait --timeout 10m

pass=$(kubectl get secret kube-prometheus-stack-grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d)

echo "Grafana: http://grafana.localhost:8088"
echo "Usuario: admin"
echo "Contraseña: $pass"
