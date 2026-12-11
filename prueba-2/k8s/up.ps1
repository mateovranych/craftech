$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

foreach ($cmd in 'docker', 'kind', 'kubectl', 'helm') {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "Falta instalar '$cmd'." }
}
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker no está corriendo: abrí Docker Desktop y reintentá." }

function Invoke-Step {
    param([scriptblock]$Command)
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $Command" }
}

if ((kind get clusters) -notcontains 'craftech') {
    Invoke-Step { kind create cluster --config kind-config.yaml --wait 120s }
}
Invoke-Step { kubectl config use-context kind-craftech }

Invoke-Step { helm upgrade --install traefik traefik --repo https://traefik.github.io/charts -n traefik --create-namespace --set service.spec.type=NodePort --set ports.web.nodePort=30080 --wait }

Invoke-Step { docker build -t craftech-backend:local ../backend }
Invoke-Step { docker build -t craftech-frontend:local ../frontend }
Invoke-Step { kind load docker-image craftech-backend:local craftech-frontend:local --name craftech }

Invoke-Step { kubectl apply -f base/namespace.yaml }
kubectl create secret generic app-env -n craftech --from-env-file=../backend/.env.postgres --dry-run=client -o yaml | kubectl apply -f -
kubectl delete job migrate -n craftech --ignore-not-found
Invoke-Step { kubectl apply -k base }
Invoke-Step { kubectl rollout restart deployment/backend deployment/frontend -n craftech }
Invoke-Step { kubectl wait --for=condition=complete job/migrate -n craftech --timeout=180s }
Invoke-Step { kubectl rollout status deployment/backend -n craftech --timeout=180s }
Invoke-Step { kubectl rollout status deployment/frontend -n craftech --timeout=180s }

Write-Host "Aplicación: http://localhost:8088"
