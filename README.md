# CloudDeploy – Automated Multi-Environment Static Website Deployment on AWS (UC11)

**Course:** AWS DevOps Engineering (ESE Practical Project)  
**Use Case:** UC11 – Static Website CI/CD with S3, CloudFront and Multi-Environment  
**Tech Stack:** HTML5, CSS3, Vanilla JS, Terraform (`>= 1.11.0`), AWS S3, CloudFront + OAC, ACM (Conditional), CodePipeline, CodeBuild, CodeConnections, IAM, CloudWatch, SNS, GitHub, Checkov

---

## 1. Architecture Overview

```mermaid
flowchart TD
    Dev["Developer Laptop (VS Code, Git, Terraform, AWS CLI)"] -->|Git Push| GH["GitHub Repository"]
    GH -->|Webhook via CodeConnections| CP["AWS CodePipeline"]

    subgraph CICD ["CI/CD & Security Pipeline"]
        CP --> CB["AWS CodeBuild (npm audit, secret scan, Checkov, tests, minify)"]
        CB -->|Versioned Artifact| ArtS3["Private S3 Artifact Bucket"]
        CB -->|Auto Deploy| StgDeploy["DeployStaging CodeBuild"]
        StgDeploy --> Approval["Manual Approval Gate"]
        Approval -->|Approved| ProdDeploy["DeployProduction CodeBuild"]
    end

    subgraph Staging ["Staging Environment"]
        StgDeploy -->|S3 Sync| S3Stg["Private S3 Bucket (Staging)"]
        StgDeploy -->|Invalidation| CFStg["CloudFront Distribution (Staging)"]
        CFStg -->|SigV4 via OAC| S3Stg
    end

    subgraph Production ["Production Environment"]
        ProdDeploy -->|S3 Sync| S3Prod["Private S3 Bucket (Production)"]
        ProdDeploy -->|Invalidation| CFProd["CloudFront Distribution (Production)"]
        CFProd -->|SigV4 via OAC| S3Prod
    end

    Users["Students, Faculty & Professor"] -->|HTTPS| CFStg
    Users -->|HTTPS| CFProd
    ACM["AWS Certificate Manager (Custom Domain Optional)"] -.->|TLS Cert| CFProd

    subgraph Observability ["Monitoring & Alerting"]
        CFStg --> CW["CloudWatch Dashboard & Alarms (us-east-1)"]
        CFProd --> CW
        S3Stg --> CW
        S3Prod --> CW
        CW -->|Alarm Trigger| SNS["Amazon SNS Email Alerts"]
    end
```

---

## 2. AWS Well-Architected Framework Six-Pillar Mapping

| Pillar | How CloudDeploy Implements It |
|---|---|
| **1. Operational Excellence** | 100% Infrastructure as Code (Terraform modules + remote state locking via `use_lockfile = true`), automated CI/CD via CodePipeline, manual approval before Production, and Git-revert rollback. |
| **2. Security** | Private S3 buckets (`Block Public Access = ON`), CloudFront OAC (SigV4), HTTPS redirect, security response headers (`HSTS`, `X-Frame-Options`, `nosniff`), least-privilege separated Staging/Prod IAM roles, `npm audit`, secret scanning, and Checkov IaC scanning. |
| **3. Reliability** | S3 99.999999999% durability, S3 Versioning for object recovery, multi-edge CloudFront caching, automated tests gating deployments, and CloudWatch alarms + SNS alerts. |
| **4. Performance Efficiency** | Global edge caching via CloudFront `Managed-CachingOptimized`, Brotli/Gzip compression, minified HTML/CSS/JS, and differentiated `Cache-Control` headers (`no-cache` for HTML, `max-age=86400` for CSS/JS). |
| **5. Cost Optimization** | Zero idle compute (no EC2, NAT Gateway, RDS, or EKS), CloudFront `PriceClass_100`, lifecycle expiration of old S3 noncurrent versions (30 days), and `BUILD_GENERAL1_SMALL` CodeBuild compute. |
| **6. Sustainability** | Serverless static hosting + CDN edge caching minimizes origin compute and data transfer energy footprint. |

---

## 3. Step-by-Step Implementation Guide (Windows + VS Code)

### Step 1: Configure AWS CLI
```powershell
aws configure
# AWS Access Key ID: <your-iam-user-access-key>
# AWS Secret Access Key: <your-iam-user-secret-key>
# Default region name: ap-south-1
# Default output format: json

aws sts get-caller-identity
```
Verify `Account`, `UserId`, and `Arn` appear without errors.

### Step 2: Initialize Git & Push to GitHub
1. Create a new repository on GitHub (e.g., `clouddeploy-aws-devops`) — keep it empty (no README/gitignore).
2. In VS Code Terminal (`C:\Users\vansh\.gemini\antigravity\scratch\clouddeploy-aws-devops`):
```powershell
git init -b main
git add .
git commit -m "feat: initial website, Terraform modules, security scans, and CI/CD pipeline"
git remote add origin https://github.com/<YOUR_GITHUB_USERNAME>/clouddeploy-aws-devops.git
git push -u origin main
```

### Step 3: Deploy Terraform Bootstrap (Remote State Bucket)
```powershell
cd terraform/bootstrap
terraform init
terraform fmt -check
terraform validate
terraform apply -auto-approve
```
Record the output `tfstate_bucket_name` (example: `clouddeploy-tfstate-123456789012-ap-south-1`).

### Step 4: Configure Environment Variables & Provision Staging
1. Edit `terraform/environments/staging/terraform.tfvars` and set `alert_email` to your real email address.
2. Run:
```powershell
cd ../environments/staging
terraform init -backend-config="bucket=<YOUR_TFSTATE_BUCKET_NAME>"
terraform validate
terraform plan
terraform apply -auto-approve
```
3. Check your email inbox and click **Confirm subscription** on the AWS SNS confirmation email for Staging.

### Step 5: Provision Production
1. Edit `terraform/environments/production/terraform.tfvars` and set `alert_email` to your real email address.
2. Run:
```powershell
cd ../production
terraform init -backend-config="bucket=<YOUR_TFSTATE_BUCKET_NAME>"
terraform validate
terraform plan
terraform apply -auto-approve
```
3. Confirm the SNS subscription email for Production.

### Step 6: Provision CodeBuild & CodePipeline + Authorize GitHub Connection
1. Edit `terraform/pipeline/terraform.tfvars`:
   - `tfstate_bucket_name = "<YOUR_TFSTATE_BUCKET_NAME>"`
   - `github_repo = "<YOUR_GITHUB_USERNAME>/clouddeploy-aws-devops"`
   - `approval_email = "<YOUR_EMAIL>"`
2. Run:
```powershell
cd ../pipeline
terraform init -backend-config="bucket=<YOUR_TFSTATE_BUCKET_NAME>"
terraform validate
terraform apply -auto-approve
```
3. **Authorize GitHub Connection in AWS Console (Mandatory One-Time Step):**
   - Open **AWS Console** -> search **Developer Tools** (or **CodePipeline**) -> **Settings -> Connections**.
   - Click `clouddeploy-github` (status: `Pending`) -> **Update pending connection** -> **Install a new app** -> select your GitHub account/repo -> **Connect**.
   - Verify status changes to **Available**.
4. Also confirm the SNS email for Manual Approval notifications.

### Step 7: Commit Updated `terraform.tfvars` (Optional) & Trigger First Pipeline Execution
In AWS Console -> **CodePipeline -> Pipelines -> `clouddeploy-pipeline`**, click **Release change** (or push a commit to GitHub `main`).
1. **Source** pulls `main` from GitHub.
2. **BuildAndTest** runs `npm audit`, `npm run secret-scan`, `checkov`, `npm test`, and `npm run build` (minifies into `dist/`).
3. **DeployStaging** syncs `dist/` to the Staging private S3 bucket and invalidates Staging CloudFront.
4. **ManualApproval** pauses execution.

### Step 8: Verify Staging & Approve Production
1. Open the Staging `cloudfront_url` (`terraform -chdir=terraform/environments/staging output -raw cloudfront_url`) in your browser — verify `Release: v1.0.0` and all 5 pages work over HTTPS.
2. Verify direct S3 access is blocked: opening `https://<staging-bucket>.s3.ap-south-1.amazonaws.com/index.html` must return **403 AccessDenied**.
3. In AWS CodePipeline -> `ManualApproval` -> click **Review -> Approve**.
4. **DeployProduction** syncs to Production S3 and invalidates Production CloudFront.
5. Open the Production `cloudfront_url` and confirm `Release: v1.0.0` is live.

### Step 9: Demonstrate Version 2 Update & Git Revert Rollback
1. **Deploy Version 2 (`v2.0.0`):**
   - Update `SITE_VERSION = "v2.0.0"` in `website/js/main.js` and update the hero badge/announcement in `website/index.html`.
   - Commit and push:
     ```powershell
     git add website/
     git commit -m "feat: release department portal v2.0.0"
     git push origin main
     ```
   - Watch CodePipeline automatically build, test, and deploy `v2.0.0` to Staging -> verify Staging shows `v2.0.0` -> Approve Production -> verify Production shows `v2.0.0`.
2. **Rollback to Version 1 (`v1.0.0`):**
   - Revert the `v2.0.0` commit safely without rewriting history:
     ```powershell
     git revert HEAD --no-edit
     git push origin main
     ```
   - CodePipeline automatically triggers, builds `v1.0.0`, deploys to Staging, waits for approval, and restores Production back to `v1.0.0` with CloudFront cache invalidation.
3. **S3 Versioning Recovery (Alternative Object-Level Rollback):**
   - Because S3 Versioning is enabled on both buckets, previous versions of `index.html` or `main.js` are retained for 30 days and can be inspected via:
     ```powershell
     aws s3api list-object-versions --bucket <PROD_BUCKET_NAME> --prefix index.html
     ```

### Step 10: CloudWatch Monitoring & Controlled Failure Simulation
1. Switch AWS Console region to **US East (N. Virginia) `us-east-1`** (where CloudFront global metrics live).
2. Open **CloudWatch -> Dashboards -> `clouddeploy-staging-dashboard`**.
3. **Trigger a controlled 4xx error spike** on Staging (note: CloudFront metrics take **2–5 minutes** to appear in CloudWatch):
   ```powershell
   1..30 | ForEach-Object {
     try { Invoke-WebRequest -Uri "https://<STAGING_CLOUDFRONT_DOMAIN>/nonexistent-page-$_.html" -UseBasicParsing } catch {}
   }
   ```
4. Wait 3–5 minutes, refresh CloudWatch -> **Alarms -> `clouddeploy-staging-cf-4xx-high`**:
   - Observe the spike in `4xxErrorRate` (> 5%).
   - Alarm transitions to `In alarm` and sends an **SNS email alert** to your inbox.
5. **Restore normal traffic** by loading valid pages (`index.html`, `courses.html`, `faculty.html`) for 2–3 minutes; the alarm automatically returns to `OK` and sends a recovery email.

### Step 11: Cost Breakdown & Safe Cleanup (`terraform destroy`)
#### Cost Estimate (Student Demo — 1 Week)
- **AWS Free Tier (first 12 months):** CloudFront includes 1 TB data transfer out & 10M HTTP/HTTPS requests/month free; CodePipeline includes 1 free active V1 pipeline/month; CodeBuild includes 100 build minutes/month on `BUILD_GENERAL1_SMALL`; CloudWatch includes 10 alarms & 3 dashboards free; SNS includes 1,000 email notifications free.
- **Potential Small Charges (even with light usage):**
  - S3 storage/requests beyond Free Tier (~$0.023/GB/month — pennies for < 5 MB).
  - CloudFront Additional Metrics (`CacheHitRate` subscription): $0.01 per 1,000,000 requests (~$0.00 for demo).
  - S3 Versioning keeps prior object versions up to 30 days (tiny KB footprint).
  - **No EC2, no NAT Gateway ($32+/mo), no RDS, no WAF ($5+/mo), no KMS CMK ($1/mo).** Estimated total student demo cost: **$0.00 – $0.50 USD**.
- **AWS Pricing Calculator:** Open `https://calculator.aws`, click **Create estimate**, search **Amazon S3** (0.1 GB, 10k requests), **Amazon CloudFront** (1 GB out, 50k HTTPS requests, Price Class 100), and **AWS CodeBuild** (30 mins `general1.small`), and export the PDF/CSV for your viva report.

#### Complete Resource Teardown (Destroy in Reverse Order!)
```powershell
# 1. Destroy Pipeline
cd terraform/pipeline
terraform destroy -auto-approve

# 2. Destroy Production
cd ../environments/production
terraform destroy -auto-approve

# 3. Destroy Staging
cd ../environments/staging
terraform destroy -auto-approve

# 4. Destroy Bootstrap Remote State Bucket
cd ../../bootstrap
terraform destroy -auto-approve
```
> **Important:** After destroying, double-check AWS Console (**S3**, **CloudFront**, **CodePipeline**, **CodeBuild**, **CloudWatch** in `us-east-1`, **Developer Tools -> Connections**) to confirm zero lingering resources.

---

## 4. Academic Evaluation Evidence Matrix (70-Mark Rubric)

| Criterion | Marks | Project Evidence |
|---|---|---|
| 1. Problem Understanding & Architecture Design | 8 | Mermaid architecture diagram, Well-Architected 6-pillar mapping, separate Staging/Prod REST origins + OAC. |
| 2. Correct Implementation of AWS Services | 12 | Real S3, CloudFront, OAC, conditional ACM, CodeConnections, CodePipeline, CodeBuild, IAM, CloudWatch, SNS. |
| 3. Infrastructure as Code & Automation | 10 | Modular Terraform (`s3`, `cloudfront`, `iam`, `monitoring`), bootstrap S3 backend with `use_lockfile = true`, `staging`/`production`/`pipeline` stacks. |
| 4. CI/CD Pipeline & Deployment Strategy | 10 | Automated GitHub trigger, `buildspec.yml`, minification, `npm test`, versioned artifacts, auto Staging deploy, Manual Approval gate, Production deploy, `git revert` rollback. |
| 5. Security & DevSecOps Practices | 8 | Block Public Access, OAC SigV4, HTTPS + security headers, separated least-privilege IAM roles, `npm audit`, `secret-scan.js`, Checkov `.checkov.yaml`. |
| 6. Monitoring, Logging & Reliability | 7 | CloudWatch Dashboard (`us-east-1`), 4xx/5xx/CacheHitRate alarms, SNS email alerts, controlled failure simulation, S3 versioning. |
| 7. Cost Awareness & Resource Hygiene | 3 | `PriceClass_100`, `BUILD_GENERAL1_SMALL`, lifecycle rules, zero NAT/EC2, AWS Pricing Calculator guide, reverse-order `terraform destroy`. |
| 8. Documentation & Version Control | 5 | `.gitignore`, `.gitattributes`, structured repo, meaningful commits, complete `README.md`. |
| 9. Demonstration & Viva | 7 | Live end-to-end demo script, slide deck outline, 25 viva Q&A below. |

---

## 5. Presentation Outline (12 Slides)

1. **Title & Team Introduction:** CloudDeploy (UC11) – Automated Multi-Environment Static Website Deployment on AWS.
2. **Problem Statement:** Manual S3 uploads cause human error, stale CDN caches, downtime, and zero staging verification.
3. **Proposed Solution:** Git-driven CI/CD pipeline with Terraform IaC, automated security/test gates, Staging auto-deploy, and Manual Approval before Production.
4. **System Architecture Diagram:** Mermaid diagram showing GitHub -> CodePipeline -> CodeBuild -> Staging/Prod S3 + CloudFront OAC + CloudWatch/SNS.
5. **AWS Services Used:** S3, CloudFront, OAC, conditional ACM, CodeConnections, CodePipeline, CodeBuild, IAM, CloudWatch, SNS.
6. **Terraform Modular IaC:** Bootstrap state bucket (`use_lockfile = true`), reusable `s3`, `cloudfront`, `iam`, `monitoring` modules, and `staging`/`production` parity.
7. **CI/CD Pipeline Workflow:** Source -> Build/Test/Scan/Minify -> Deploy Staging -> Manual Approval -> Deploy Production.
8. **Security & DevSecOps:** Private S3 (403 direct access), OAC SigV4, HTTPS + HSTS, separate Staging/Prod IAM roles, `npm audit`, secret scan, Checkov.
9. **Monitoring & Rollback:** CloudWatch dashboard (`us-east-1`), 4xx/5xx/CacheHitRate alarms, SNS email alert, `git revert` rollback & S3 Versioning.
10. **Live Results & Verification:** Screenshots of Staging & Production HTTPS URLs (`v1.0.0` -> `v2.0.0` -> rollback `v1.0.0`) and 403 S3 block proof.
11. **Cost & Resource Management:** Free Tier coverage, `PriceClass_100`, ~$0.00–$0.50 demo cost, clean `terraform destroy`.
12. **Conclusion & Future Scope:** Summary of achievements; future additions (Route 53 custom domain + ACM DNS automation, WAFv2, Lighthouse CI).

---

## 6. 5–7 Minute Live Demonstration Script

- **0:00–1:00 (Problem & Architecture):** Show the architecture diagram and explain why S3 buckets remain private with CloudFront OAC.
- **1:00–2:00 (Website & Code):** Show the responsive IT Department portal live on both Staging and Production CloudFront URLs (`v1.0.0`), and show a direct S3 URL returning `403 AccessDenied`.
- **2:00–3:30 (Terraform & Security):** Show `terraform/modules/` and explain `use_lockfile = true`, separate Staging/Prod IAM roles, and Checkov/secret scan outputs.
- **3:30–5:00 (CI/CD Live Commit + Manual Approval):** Edit `SITE_VERSION` to `v2.0.0`, push to GitHub, show CodePipeline automatically running `BuildAndTest` -> `DeployStaging`, refresh Staging to prove `v2.0.0` is live while Production still shows `v1.0.0`, then click **Approve** on `ManualApproval` and verify Production updates to `v2.0.0`.
- **5:00–6:00 (Rollback & Monitoring):** Run `git revert HEAD --no-edit && git push` to demonstrate automated rollback to `v1.0.0`, and open the `us-east-1` CloudWatch dashboard + SNS alarm email screenshot.
- **6:00–6:30 (Cost & Cleanup):** Summarize cost (< $0.50 / Free Tier) and show the `terraform destroy` teardown sequence.

---

## 7. 25 Technical Viva Questions & Answers

1. **Why use CloudFront OAC instead of making the S3 bucket public?**  
   OAC keeps S3 completely private (`Block Public Access` ON) and ensures CloudFront signs requests with AWS SigV4 so users cannot bypass CloudFront security headers or caching.
2. **Why must we use S3 REST endpoints instead of S3 static website endpoints with OAC?**  
   S3 static website endpoints do not support SigV4 authenticated origin requests from OAC; OAC only works with S3 REST API endpoints (`bucket.s3.region.amazonaws.com`).
3. **How does the S3 bucket policy restrict access to only your CloudFront distribution?**  
   Using an IAM policy condition `StringEquals` checking `AWS:SourceArn` equals the specific CloudFront distribution ARN.
4. **Why is ACM conditional in your Terraform code, and why must it be in `us-east-1`?**  
   ACM certificates for CloudFront must live in `us-east-1` regardless of S3 region. Without a purchased domain, CloudFront automatically provides HTTPS on `*.cloudfront.net`.
5. **What is `use_lockfile = true` in Terraform's S3 backend?**  
   Modern native S3 state locking (Terraform 1.10+/1.11+) that writes a `.tflock` lock file in S3 instead of requiring a separate DynamoDB table.
6. **Why is `terraform/bootstrap` separated from `staging` and `production`?**  
   You cannot store state in an S3 bucket before the bucket exists; bootstrap creates the remote state bucket first using local state.
7. **How do you achieve environment parity between Staging and Production?**  
   Both environments call the exact same reusable Terraform modules (`s3`, `cloudfront`, `monitoring`) and differ only in `terraform.tfvars`.
8. **Why do we have separate IAM roles for Staging deploy and Production deploy?**  
   Least privilege: a compromised or misconfigured Staging deploy job cannot touch Production S3 or Production CloudFront.
9. **Why did you avoid `AdministratorAccess` for CodeBuild/CodePipeline?**  
   Violates least privilege; if build code is compromised, attackers could access unrelated AWS services or delete the account.
10. **What is AWS CodeConnections (CodeStar Connections) and why use it?**  
    An OAuth-based AWS-managed GitHub integration that avoids storing long-lived GitHub Personal Access Tokens in Terraform or CodeBuild.
11. **What happens in `buildspec.yml` before any deployment occurs?**  
    It runs `npm audit --audit-level=high`, `secret-scan.js`, `checkov` IaC scan, `npm test`, and HTML/CSS/JS minification. If any gate fails, the pipeline stops.
12. **Why does CloudFront cache invalidation run after `aws s3 sync`?**  
    Edge locations cache old files until TTL expires; invalidating `/*` forces edge nodes to fetch newly deployed files immediately.
13. **Why do HTML files use `Cache-Control: no-cache` while CSS/JS use `max-age=86400`?**  
    Ensures users always validate for updated HTML entry points while keeping static styling/scripts fast in browser/edge caches.
14. **How does the Manual Approval stage protect Production?**  
    CodePipeline halts before `DeployProduction` until an authorized reviewer inspects Staging and explicitly clicks Approve in the AWS Console.
15. **How does `git revert` perform rollback compared to `git reset`?**  
    `git revert` creates a new commit that safely undoes the bad commit while preserving full audit history and automatically re-triggering CI/CD.
16. **How does S3 Versioning complement Git rollback?**  
    If an object is accidentally deleted or overwritten directly in S3, S3 Versioning retains prior object versions so they can be restored immediately.
17. **Why are CloudWatch metrics for CloudFront viewed in `us-east-1`?**  
    CloudFront is a global service whose CloudWatch metrics and alarms are aggregated exclusively in `us-east-1` (N. Virginia).
18. **Why is there a delay before CloudWatch alarms trigger during failure simulation?**  
    CloudFront metrics take 2–5 minutes to aggregate globally and propagate to CloudWatch before the evaluation period completes.
19. **What is the difference between `4xxErrorRate` and `5xxErrorRate`?**  
    `4xx` indicates client/not-found errors (e.g., 404 missing page, 403 denied), whereas `5xx` indicates origin/server-side failures.
20. **How does Checkov improve DevSecOps in this pipeline?**  
    Checkov scans Terraform `.tf` files statically before/during CI to catch misconfigurations like unencrypted buckets, public access, or overly permissive IAM.
21. **Why is `.gitignore` critical in Terraform projects?**  
    Prevents `.tfstate` files, `.terraform/` binaries, `.env`, and credential files from leaking onto GitHub.
22. **Why did you include `.gitattributes` with `eol=lf`?**  
    Developing on Windows uses CRLF line endings, which can break Linux shell scripts (`scripts/deploy.sh`) inside CodeBuild unless normalized to LF.
23. **How are Staging and Production CloudFront Distribution IDs stored safely?**  
    Stored in AWS SSM Parameter Store (`/<project>/<env>/cloudfront_distribution_id`) and injected by Terraform, never hardcoded in Git.
24. **How did you keep this architecture cost-conscious for a student demo?**  
    Avoided EC2, NAT Gateways, RDS, and WAF; used `PriceClass_100`, `BUILD_GENERAL1_SMALL`, Free Tier S3/CloudFront, and S3 lifecycle cleanup.
25. **In what order must `terraform destroy` be executed and why?**  
    Reverse dependency order (`pipeline` -> `production` -> `staging` -> `bootstrap`), because Pipeline reads Staging/Prod remote state and all stacks store state in the Bootstrap bucket.
