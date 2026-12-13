$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $PSScriptRoot
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host " CloudDeploy Automated Multi-Env AWS Deployment" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

# Clear any stale expired session tokens from current terminal before checking AWS CLI
Remove-Item Env:AWS_ACCESS_KEY_ID, Env:AWS_SECRET_ACCESS_KEY, Env:AWS_SESSION_TOKEN -ErrorAction SilentlyContinue

# 1. Verify AWS CLI credentials and export them for Terraform
Write-Host "`n[1/5] Checking active AWS account..." -ForegroundColor Yellow
$IdentityJson = aws sts get-caller-identity 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: AWS CLI is not configured or session expired. Run 'aws login' or 'aws configure' first." -ForegroundColor Red
    exit 1
}
$Identity = $IdentityJson | ConvertFrom-Json
$AccountId = $Identity.Account
Write-Host "Active AWS Account ID: $AccountId ($($Identity.Arn))" -ForegroundColor Green

$ErrorActionPreference = "Continue"
$CredsJson = aws configure export-credentials --format process 2>$null
$CredsExit = $LASTEXITCODE
$ErrorActionPreference = "Stop"

if ($CredsExit -eq 0 -and $CredsJson) {
    $Creds = $CredsJson | ConvertFrom-Json
    $env:AWS_ACCESS_KEY_ID = $Creds.AccessKeyId
    $env:AWS_SECRET_ACCESS_KEY = $Creds.SecretAccessKey
    if ($Creds.SessionToken) {
        $env:AWS_SESSION_TOKEN = $Creds.SessionToken
    } else {
        Remove-Item Env:AWS_SESSION_TOKEN -ErrorAction SilentlyContinue
    }
    $env:AWS_DEFAULT_REGION = "ap-south-1"
    Write-Host "Synced AWS CLI credentials into Terraform session." -ForegroundColor Green
}

# 2. Deploy Bootstrap (reuse/import if bucket already exists in account)
Write-Host "`n[2/5] Preparing Terraform Remote State Bucket..." -ForegroundColor Yellow
$BootstrapDir = Join-Path $RootDir "terraform\bootstrap"
$ExpectedBucket = "clouddeploy-tfstate-$AccountId-ap-south-1"

Push-Location $BootstrapDir
terraform init -input=false
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }

$ErrorActionPreference = "Continue"
aws s3api head-bucket --bucket $ExpectedBucket *> $null
$BucketExists = ($LASTEXITCODE -eq 0)
$StateResources = terraform state list 2>$null
$ErrorActionPreference = "Stop"

if ($BucketExists -and -not ($StateResources -contains "aws_s3_bucket.tfstate")) {
    Write-Host "Existing state bucket found ($ExpectedBucket) - importing cleanly..." -ForegroundColor Cyan
    terraform import aws_s3_bucket.tfstate $ExpectedBucket
}

terraform apply -auto-approve
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
$TfStateBucket = (terraform output -raw tfstate_bucket_name).Trim()
Pop-Location
Write-Host "Remote State Bucket: $TfStateBucket" -ForegroundColor Green

# Automatically update tfstate_bucket_name in terraform/pipeline/terraform.tfvars
$PipelineTfvarsPath = Join-Path $RootDir "terraform\pipeline\terraform.tfvars"
$TfvarsContent = Get-Content -Path $PipelineTfvarsPath -Raw
$UpdatedTfvars = $TfvarsContent -replace 'tfstate_bucket_name\s*=\s*"[^"]*"', "tfstate_bucket_name = `"$TfStateBucket`""
Set-Content -Path $PipelineTfvarsPath -Value $UpdatedTfvars -NoNewline

# 3. Deploy Staging
Write-Host "`n[3/5] Deploying Staging environment..." -ForegroundColor Yellow
Push-Location (Join-Path $RootDir "terraform\environments\staging")
terraform init -reconfigure -input=false -backend-config="bucket=$TfStateBucket"
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
terraform apply -auto-approve
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
$StagingUrl = (terraform output -raw cloudfront_url).Trim()
Pop-Location

# 4. Deploy Production
Write-Host "`n[4/5] Deploying Production environment..." -ForegroundColor Yellow
Push-Location (Join-Path $RootDir "terraform\environments\production")
terraform init -reconfigure -input=false -backend-config="bucket=$TfStateBucket"
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
terraform apply -auto-approve
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
$ProductionUrl = (terraform output -raw cloudfront_url).Trim()
Pop-Location

# 5. Deploy CI/CD Pipeline
Write-Host "`n[5/5] Deploying CodeBuild & CodePipeline..." -ForegroundColor Yellow
Push-Location (Join-Path $RootDir "terraform\pipeline")
terraform init -reconfigure -input=false -backend-config="bucket=$TfStateBucket"
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
terraform apply -auto-approve
if ($LASTEXITCODE -ne 0) { Pop-Location; exit 1 }
Pop-Location

Write-Host "`n==================================================" -ForegroundColor Green
Write-Host " DEPLOYMENT INFRASTRUCTURE COMPLETE!" -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Green
Write-Host "Staging URL    : $StagingUrl"
Write-Host "Production URL : $ProductionUrl"
Write-Host "`nNext 3 quick steps:" -ForegroundColor Cyan
Write-Host "1. Push latest code to GitHub so CodeBuild uses updated scripts: git add . ; git commit -m 'chore: deploy config' ; git push origin main"
Write-Host "2. Open your email (vanshikachoudhary0408@gmail.com) and click 'Confirm subscription' on the AWS SNS emails."
Write-Host "3. In AWS Console (ap-south-1) -> CodePipeline -> Settings -> Connections -> click 'itcloud-github' -> 'Update pending connection' -> connect GitHub, then click 'Release change' on 'itcloud-pipeline'."
