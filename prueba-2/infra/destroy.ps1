$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot
if ((aws configure list-profiles 2>$null) -contains 'craftech-tf') { $env:AWS_PROFILE = 'craftech-tf' }

$cluster = terraform output -raw cluster_name 2>$null
$region  = terraform output -raw region 2>$null
if ($cluster) {
    aws eks update-kubeconfig --name $cluster --region $region
    helm uninstall traefik -n traefik --wait
    kubectl delete namespace craftech --wait --timeout=300s
    Start-Sleep -Seconds 60
}

terraform destroy -input=false -auto-approve
if ($LASTEXITCODE -ne 0) { Write-Warning "Terraform no pudo borrar todo: volvé a ejecutar .\destroy.ps1 y revisá la consola de AWS (EC2, VPC, RDS)." }
