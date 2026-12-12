$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

foreach ($cmd in 'kubectl', 'helm') {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "Falta instalar '$cmd'." }
}
if ((kind get clusters) -notcontains 'craftech') { throw "No existe el cluster 'craftech': corré primero k8s\up.ps1." }

function Invoke-Step {
    param([scriptblock]$Command)
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $Command" }
}

Invoke-Step { kubectl config use-context kind-craftech }

Invoke-Step { helm upgrade --install kube-prometheus-stack kube-prometheus-stack --repo https://prometheus-community.github.io/helm-charts --version 96.2.1 -n monitoring --create-namespace -f observability/kube-prometheus-stack.yaml --wait --timeout 10m }
Invoke-Step { helm upgrade --install loki loki --repo https://grafana.github.io/helm-charts --version 7.7.0 -n monitoring -f observability/loki.yaml --wait --timeout 10m }
Invoke-Step { helm upgrade --install alloy alloy --repo https://grafana.github.io/helm-charts --version 1.16.1 -n monitoring -f observability/alloy.yaml --wait --timeout 10m }

$pass = kubectl get secret kube-prometheus-stack-grafana -n monitoring -o jsonpath='{.data.admin-password}'
$pass = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($pass))

Write-Host "Grafana: http://grafana.localhost:8088"
Write-Host "Usuario: admin"
Write-Host "Contraseña: $pass"
