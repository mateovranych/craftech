param([switch]$DestroyWhenDone)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if ((aws configure list-profiles 2>$null) -contains 'craftech-tf') { $env:AWS_PROFILE = 'craftech-tf' }

function Invoke-Step {
    param([scriptblock]$Command)
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $Command" }
}

Invoke-Step { terraform init -input=false }
Invoke-Step { terraform apply -input=false -auto-approve }

$region   = terraform output -raw region
$cluster  = terraform output -raw cluster_name
$ecrBack  = terraform output -raw ecr_backend
$ecrFront = terraform output -raw ecr_frontend
$dbHost   = terraform output -raw db_host
$dbUser   = terraform output -raw db_user
$dbName   = terraform output -raw db_name
$dbPass   = terraform output -raw db_password

Invoke-Step { aws eks update-kubeconfig --name $cluster --region $region }

$tag = Get-Date -Format 'yyyyMMddHHmm'
$registry = $ecrBack.Split('/')[0]

$dockerCfg = Join-Path $env:TEMP 'craftech-docker'
$dockerSrc = Join-Path $env:USERPROFILE '.docker'
New-Item -ItemType Directory -Force -Path $dockerCfg | Out-Null
if (Test-Path "$dockerSrc\contexts") { Copy-Item "$dockerSrc\contexts" $dockerCfg -Recurse -Force }
$cfg = if (Test-Path "$dockerSrc\config.json") { Get-Content "$dockerSrc\config.json" -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
$cfg.PSObject.Properties.Remove('credsStore')
$cfg.PSObject.Properties.Remove('credHelpers')
$token = aws ecr get-login-password --region $region
if ($LASTEXITCODE -ne 0 -or -not $token) { throw "No se pudo obtener el token de ECR" }
$auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("AWS:$token"))
$cfg | Add-Member -NotePropertyName auths -NotePropertyValue ([pscustomobject]@{ $registry = [pscustomobject]@{ auth = $auth } }) -Force
$cfg | ConvertTo-Json -Depth 10 | Set-Content -Path "$dockerCfg\config.json" -Encoding ascii
$env:DOCKER_CONFIG = $dockerCfg
try {
    Invoke-Step { docker build -t "${ecrBack}:$tag" ../backend }
    Invoke-Step { docker build -t "${ecrFront}:$tag" ../frontend }
    Invoke-Step { docker push "${ecrBack}:$tag" }
    Invoke-Step { docker push "${ecrFront}:$tag" }
}
finally {
    Remove-Item Env:DOCKER_CONFIG -ErrorAction SilentlyContinue
    Remove-Item $dockerCfg -Recurse -Force -ErrorAction SilentlyContinue
}

Invoke-Step { helm upgrade --install traefik traefik --repo https://traefik.github.io/charts -n traefik --create-namespace --wait --timeout 10m }

Invoke-Step { kubectl apply -f ../k8s/base/namespace.yaml }
$envFile = Join-Path $env:TEMP 'craftech-app.env'
@(
    'DATABASE=postgres'
    "SQL_DATABASE=$dbName"
    "SQL_USER=$dbUser"
    "SQL_PASSWORD=$dbPass"
) | Set-Content -Path $envFile -Encoding ascii
kubectl create secret generic app-env -n craftech --from-env-file=$envFile --dry-run=client -o yaml | kubectl apply -f -
Remove-Item $envFile -Force
kubectl create service externalname db -n craftech --external-name $dbHost --dry-run=client -o yaml | kubectl apply -f -

kubectl delete job migrate -n craftech --ignore-not-found
(kubectl kustomize ../k8s/aws) `
    -replace 'image: craftech-backend:local', "image: ${ecrBack}:$tag" `
    -replace 'image: craftech-frontend:local', "image: ${ecrFront}:$tag" |
    kubectl apply -f -
if ($LASTEXITCODE -ne 0) { throw "Fallo al aplicar los manifests" }

Invoke-Step { kubectl wait --for=condition=complete job/migrate -n craftech --timeout=300s }
Invoke-Step { kubectl rollout status deployment/backend -n craftech --timeout=300s }
Invoke-Step { kubectl rollout status deployment/frontend -n craftech --timeout=300s }

$lb = ''
for ($i = 0; $i -lt 30 -and -not $lb; $i++) {
    $lb = kubectl get svc traefik -n traefik -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
    if (-not $lb) { Start-Sleep -Seconds 10 }
}
Write-Host "Verificando http://$lb (el DNS del balanceador puede tardar unos minutos)..."
$ready = $false
for ($i = 0; $i -lt 60 -and -not $ready; $i++) {
    try { $ready = (Invoke-WebRequest -Uri "http://$lb/" -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200 } catch { Start-Sleep -Seconds 10 }
}
if (-not $ready) { throw "La página no respondió en http://$lb" }

$user = "verif$(Get-Random)"
$reg = Invoke-RestMethod -Method Post -Uri "http://$lb/api/users/register" -ContentType 'application/json' `
    -Body (@{ username = $user; email = "$user@test.com"; password = 'Test1234!' } | ConvertTo-Json)
if (-not $reg.success) { throw "Falló el registro: $($reg | ConvertTo-Json -Compress)" }
$login = Invoke-RestMethod -Method Post -Uri "http://$lb/api/users/login" -ContentType 'application/json' `
    -Body (@{ email = "$user@test.com"; password = 'Test1234!' } | ConvertTo-Json)
if (-not $login.success) { throw "Falló el inicio de sesión" }

Write-Host ""
Write-Host "OK: la página responde y el registro y el inicio de sesión funcionan (datos en RDS)."
Write-Host "Aplicación: http://$lb"

if ($DestroyWhenDone) {
    Read-Host "Sacá las capturas que necesites. Enter para DESTRUIR todo (Ctrl+C para conservarlo)"
    & "$PSScriptRoot\destroy.ps1"
} else {
    Write-Host "Cuando termines: .\destroy.ps1 (si lo dejás encendido cuesta unos USD 7 por día)"
}
