#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

for cmd in docker kind kubectl helm; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Falta instalar '$cmd'." >&2; exit 1; }
done
docker info >/dev/null 2>&1 || { echo "Docker no está corriendo: abrí Docker Desktop y reintentá." >&2; exit 1; }

if ! kind get clusters | grep -qx craftech; then
  kind create cluster --config kind-config.yaml --wait 120s
fi
kubectl config use-context kind-craftech

helm upgrade --install traefik traefik --repo https://traefik.github.io/charts \
  -n traefik --create-namespace \
  --set service.spec.type=NodePort --set ports.web.nodePort=30080 --wait

docker build -t craftech-backend:local ../backend
docker build -t craftech-frontend:local ../frontend
kind load docker-image craftech-backend:local craftech-frontend:local --name craftech

kubectl apply -f base/namespace.yaml
kubectl create secret generic app-env -n craftech --from-env-file=../backend/.env.postgres \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl delete job migrate -n craftech --ignore-not-found
kubectl apply -k base
kubectl rollout restart deployment/backend deployment/frontend -n craftech
kubectl wait --for=condition=complete job/migrate -n craftech --timeout=180s
kubectl rollout status deployment/backend -n craftech --timeout=180s
kubectl rollout status deployment/frontend -n craftech --timeout=180s

echo "Aplicación: http://localhost:8088"
