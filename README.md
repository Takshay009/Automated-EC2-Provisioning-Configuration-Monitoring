# Automated EC2 Provisioning, Configuration & Monitoring

End-to-end Terraform project that provisions, configures, and monitors an AWS EC2 web server without manual console setup or SSH access.

## Architecture

```text
Internet (HTTP :80)
       |
       v
VPC (10.0.0.0/16) -> Public Subnet (10.0.1.0/24) -> IGW + Route Table
       |
       v
EC2 (Amazon Linux 2023, t3.micro, IMDSv2, encrypted gp3, SSM access)
  |-- nginx (bootstrapped via user_data.sh.tpl)
  |-- CloudWatch Agent (disk, mem, nginx pid_count + nginx/cloud-init logs)
       |
       v
Amazon CloudWatch (detailed 1-min metrics, 2 log groups, 5-widget dashboard, 5 alarms)
       |
       v
Amazon SNS topic -> Email notification
```

## Project Layout

- `modules/network` — VPC, public subnet, internet gateway, public route table, and security group (HTTP :80 in, no SSH).
- `modules/compute` — Latest AL2023 AMI lookup, IAM role/instance profile (SSM + CloudWatch Agent), pre-created CloudWatch log groups, encrypted `gp3` EC2 instance, and `user_data.sh.tpl` bootstrap.
- `modules/monitoring` — SNS topic + email subscription, 5 CloudWatch metric alarms, and 5-widget CloudWatch dashboard.
- `envs/dev.tfvars.example`, `envs/prod.tfvars.example` — Environment variable templates (copy to gitignored `*.tfvars`).
- `.tflint.hcl`, `.github/workflows/terraform-ci.yml` — Lint config and GitHub Actions CI (`fmt`, `validate`, `tflint`, Trivy).
- [`docs/runbook.md`](docs/runbook.md) — Alarms, test procedures, drift check, troubleshooting, and security/cost notes.
- [`docs/kpi-results.md`](docs/kpi-results.md) — Measured KPIs and verification evidence index.
- [`docs/requirement.md`](docs/requirement.md) — Project requirements and deliverables.

## Prerequisites

- AWS account with credentials configured via AWS CLI (`aws configure` or SSO profile).
- Terraform `>= 1.5` (validated with `v1.17.3` and `hashicorp/aws ~> 6.23`).
- AWS CLI v2.
- An email inbox to confirm the SNS subscription.

## Quick Setup

1. Copy the example variables file and set `environment` and `alert_email`:

   ```powershell
   Copy-Item envs/dev.tfvars.example terraform.tfvars
   ```

2. Initialize, preview, and apply:

   ```powershell
   terraform init
   terraform plan
   terraform apply
   ```

   For isolated multi-environment local states (`dev` vs `prod`), use Terraform workspaces:

   ```powershell
   terraform workspace new dev
   terraform apply -var-file=envs/dev.tfvars

   terraform workspace new prod
   terraform apply -var-file=envs/prod.tfvars
   ```

3. Click **Confirm subscription** in the AWS SNS confirmation email. Without confirmation, alert emails are dropped silently.

## Proof

![Web Server Page](docs/web-page.png)
![CloudWatch Dashboard](docs/cloudwatch-dashboard.png)

Additional screenshots and the exported [`docs/dashboard.json`](docs/dashboard.json) are indexed in [`docs/kpi-results.md`](docs/kpi-results.md) and [`docs/runbook.md`](docs/runbook.md).

## KPI Summary

Measured on `dev` (`ap-south-1`, `t3.micro`, instance `i-0f3fbfd49088ff9ac`):

| KPI | Measured Value | Notes |
| --- | --- | --- |
| Provisioning Time | `init`: **2.35 s**, `apply`: **35.24 s** (~37.6 s total) | See [`docs/kpi-results.md`](docs/kpi-results.md). |
| Alarm Response Time | **3 min 47 s** (load start to email) | Real CPU load test. Breached `> 70%` at `08:18 UTC` (`99.65%`) and `08:19 UTC` (`100.0%`); `ALARM` at `08:20:55 UTC`. |
| Configuration Drift Incidents | **0** (exit code `0`) | Verified with `terraform plan -detailed-exitcode`. |
| Resource Utilization | CPU: `0.69%–0.77%` idle (`41.41%` boot, `99.65%–100%` load)<br>Disk (`/`): `23.295%`<br>Memory: `23.4%–25.36%`<br>Network: `6.86–15.11 KB` idle (`~3.225 MB` peak) | Observed on CloudWatch dashboard and alarm graphs. |

`mem_high`, `nginx_down`, and CloudWatch Logs shipping are not yet verified in a live AWS run.

## Tear Down

```powershell
terraform destroy
```

Confirm in AWS Console (`ap-south-1`) that the EC2 instance is **Terminated** and the VPC, dashboard, all 5 alarms, both log groups, SNS topic, and IAM role are deleted.
