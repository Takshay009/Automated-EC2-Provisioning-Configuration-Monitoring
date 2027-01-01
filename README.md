# Automated EC2 Provisioning, Configuration & Monitoring

## Purpose

This project provisions, configures, and monitors an AWS EC2 web server end-to-end with Terraform—removing manual console setup, SSH configuration, and blind spots around instance health. The codebase is organized into three reusable modules (`network`, `compute`, and `monitoring`).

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

## Module Layout

- `modules/network` — VPC, public subnet, internet gateway, public route table, and security group (HTTP :80 in, no SSH).
- `modules/compute` — Latest AL2023 AMI lookup, IAM role/instance profile (SSM + CloudWatch Agent), pre-created CloudWatch log groups, encrypted `gp3` EC2 instance, and `user_data.sh.tpl` bootstrap.
- `modules/monitoring` — SNS topic + email subscription, 5 CloudWatch metric alarms, and 5-widget CloudWatch dashboard.
- `envs/dev.tfvars.example`, `envs/prod.tfvars.example` — Environment variable templates (copy to gitignored `*.tfvars`).
- `.tflint.hcl`, `.github/workflows/terraform-ci.yml` — Lint rules and CI pipeline (`fmt`, `validate`, `tflint`, Trivy secret + advisory misconfig scans).
- `docs/` — Collected dashboard export (`dashboard.json`) and verification screenshots.

## Prerequisites

- AWS account with credentials configured via AWS CLI (`aws configure` or SSO profile).
- Terraform `>= 1.5` (validated with `v1.17.3` and `hashicorp/aws ~> 6.23`).
- AWS CLI v2.
- An email inbox to confirm the SNS subscription.

## Provision

1. Copy the example variables file and set your values:

   ```powershell
   Copy-Item envs/dev.tfvars.example terraform.tfvars
   ```

   Required values in `terraform.tfvars`:

   ```hcl
   environment = "dev"
   alert_email = "you@example.com"
   ```

   Optional overrides exposed at root (`variables.tf`): `project`, `region`, `vpc_cidr`, `subnet_cidr`, `allowed_http_cidr`, `instance_type`, `root_volume_size`, `cpu_threshold`, `disk_threshold`, `mem_threshold`, and `log_retention_days`.

2. Initialize, preview, and apply:

   ```powershell
   terraform init
   terraform plan
   terraform apply
   ```

   For isolated multi-environment local states (`dev` vs `prod`), use Terraform workspaces with per-environment tfvars files:

   ```powershell
   terraform workspace new dev
   terraform apply -var-file=envs/dev.tfvars

   terraform workspace new prod
   terraform apply -var-file=envs/prod.tfvars
   ```

3. Confirm the SNS subscription: open the **AWS Notification - Subscription Confirmation** email and click **Confirm subscription**. Without confirmation, alert emails are dropped silently.

## Verify

1. Inspect outputs:

   ```powershell
   terraform output
   ```

2. Open `web_url` (`http://<public_ip>`) in a browser and confirm nginx serves `ec2-monitoring - dev`.

   ![Web Server Page](docs/web-page.png)

3. Wait ~5 minutes after apply for CloudWatch Agent to publish custom metrics, then open **CloudWatch > Dashboards > `ec2-monitoring-dev-dashboard`** (default region `ap-south-1`).

   ![CloudWatch Dashboard](docs/cloudwatch-dashboard.png)

   The exported dashboard definition is stored in [`docs/dashboard.json`](docs/dashboard.json).

4. Open **CloudWatch > Alarms > All alarms** and confirm all 5 alarms show green **OK** (`cpu-high`, `disk-high`, `mem-high`, `nginx-down`, `status-check-failed`), and confirm **CloudWatch > Log groups** contains `/ec2/ec2-monitoring-dev/nginx-error` and `/ec2/ec2-monitoring-dev/cloud-init-output`.

   ![CloudWatch Alarms Overview](docs/alarms-overview.png)

## Monitor

All alarms send notifications to the `ec2-monitoring-dev-alerts` SNS topic on both `ALARM` and `OK` transitions.

| Alarm Name | Namespace / Metric | Threshold | Window | Action When Triggered |
| --- | --- | --- | --- | --- |
| `ec2-monitoring-dev-cpu-high` | `AWS/EC2` `CPUUtilization` (`Average`) | `> 70%` (`var.cpu_threshold`) | 2 x 60s | Inspect running processes via SSM (`top` / `htop`), stop runaway jobs, or scale instance type. |
| `ec2-monitoring-dev-disk-high` | `CWAgent` `disk_used_percent` (`Average`, `/`) | `> 80%` (`var.disk_threshold`) | 2 x 60s | Check disk usage (`df -h`, `du -sh /*`), prune logs/temp files, or grow `root_volume_size`. |
| `ec2-monitoring-dev-mem-high` | `CWAgent` `mem_used_percent` (`Average`) | `> 80%` (`var.mem_threshold`) | 2 x 60s | Inspect memory usage via SSM (`free -h`, `ps aux --sort=-%mem`), restart leaking services, or scale instance type. |
| `ec2-monitoring-dev-nginx-down` | `CWAgent` `procstat_lookup_pid_count` (`Minimum`, `exe=nginx`, `pid_finder=native`) | `< 1` | 2 x 60s | Check `systemctl status nginx` and `/ec2/ec2-monitoring-dev/nginx-error` logs, fix config errors, and restart nginx. |
| `ec2-monitoring-dev-status-check-failed` | `AWS/EC2` `StatusCheckFailed` (`Maximum`) | `> 0` | 2 x 60s | Inspect EC2 status checks and console log; reboot or replace the instance if hardware/OS check fails. |

Detailed alarm views:

![CPU High Alarm](docs/alarm-cpu-high.png)
![Disk High Alarm](docs/alarm-disk-high.png)
![Status Check Failed Alarm](docs/alarm-status-check-failed.png)

## Test Alarms

### Real CPU Load Test (SSM Session Manager — Recommended)

1. Open **EC2 > Instances**, select `ec2-monitoring-dev-web`, and click **Connect > Session Manager > Connect**.
2. Start two CPU workers (`t3.micro` has 2 vCPUs; a single worker caps near 50%):

   ```bash
   yes > /dev/null & yes > /dev/null &
   ```

3. Wait 2–4 minutes until `ec2-monitoring-dev-cpu-high` breaches `> 70%` for two consecutive 60-second datapoints and sends the SNS email.
4. Stop the workers immediately:

   ```bash
   pkill yes
   ```

5. Confirm CPU drops back to idle and the alarm returns to `OK`.

Captured proof from the real CPU load test:

![CPU Load Spike on Dashboard](docs/cpu-load-spike.png)
![SNS Alarm Email](docs/sns-alarm-email.png)
![Dashboard After Recovery](docs/cpu-recovery.png)

### Quick Notification Test (`set-alarm-state`)

To verify the `Alarm -> SNS -> Email` path without generating CPU load:

```powershell
aws cloudwatch set-alarm-state --region ap-south-1 --alarm-name ec2-monitoring-dev-cpu-high --state-value ALARM --state-reason "Testing SNS email delivery"
```

CloudWatch re-evaluates real CPU every 60 seconds and automatically resets the alarm to `OK` within ~1–3 minutes. To reset immediately instead:

```powershell
aws cloudwatch set-alarm-state --region ap-south-1 --alarm-name ec2-monitoring-dev-cpu-high --state-value OK --state-reason "Manual reset after test"
```

### Optional Nginx Down Test

1. Connect via **Session Manager** and stop nginx:

   ```bash
   sudo systemctl stop nginx
   ```

2. Wait 2–4 minutes until `ec2-monitoring-dev-nginx-down` sends the SNS alert email.
3. Restart nginx and confirm recovery:

   ```bash
   sudo systemctl start nginx
   ```

### Optional Disk Test

Check free space first (`df -h /`). Never fill the 8 GiB root volume to 100%, because doing so can break SSM and nginx. Create a temporary file sized to push usage around ~85%, wait for the alert, then delete it with `sudo rm -f /tmp/filltest`.

## Drift Check

```powershell
terraform plan -detailed-exitcode
echo "Exit code: $LASTEXITCODE"
```

- `0` — No drift detected.
- `1` — Error running plan.
- `2` — Drift detected outside Terraform.

Because `aws_instance.web` sets `lifecycle { ignore_changes = [ami] }`, new Amazon Linux 2023 releases do not trigger false drift or unintended instance replacement.

## Tear Down

```powershell
terraform destroy
```

Confirm in the AWS Console (`ap-south-1`) that no resources remain:

- EC2 instance `ec2-monitoring-dev-web` is **Terminated**.
- VPC `ec2-monitoring-dev-vpc` is deleted.
- CloudWatch dashboard `ec2-monitoring-dev-dashboard` and all 5 `ec2-monitoring-dev-*` alarms are deleted.
- CloudWatch log groups `/ec2/ec2-monitoring-dev/nginx-error` and `/ec2/ec2-monitoring-dev/cloud-init-output` are deleted.
- SNS topic `ec2-monitoring-dev-alerts` is deleted.
- IAM role `ec2-monitoring-dev-ec2-role` is deleted.

## Troubleshooting

- **SSM shows "Not connected"**: Verify the instance has `ec2-monitoring-dev-ec2-profile` attached with `AmazonSSMManagedInstanceCore`, outbound HTTPS (`443`) is allowed in the security group, and the instance has booted into a public subnet with internet route.
- **Disk or Memory widgets stay empty**: Connect via SSM and check the CloudWatch Agent and bootstrap output:

  ```bash
  sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status
  sudo tail -n 50 /var/log/cloud-init-output.log
  ```

- **No alarm email arrives**: Confirm the subscription status is **Confirmed** (not `PendingConfirmation`) in **SNS > Topics > `ec2-monitoring-dev-alerts`**, and check spam/junk folders.

## Security & Cost Notes

- **No SSH**: Port 22 is closed. Interactive shell access uses AWS Systems Manager Session Manager.
- **IMDSv2 enforced**: `http_tokens = "required"` disables legacy IMDSv1.
- **Encrypted storage**: Root EBS volume is encrypted `gp3`.
- **Tagging**: `provider.aws.default_tags` applies `Project`, `Environment`, and `ManagedBy = "terraform"` to supported resources; compute, network, and IAM resources also include `Name` tags.
- **No secrets or state in Git**: `.gitignore` excludes `.terraform/`, `*.tfstate`, `*.tfstate.*`, and `*.tfvars` (only `*.tfvars.example` is tracked). `alert_email` is marked `sensitive = true`.
- **Dev-only defaults**: HTTP port 80 is open to `0.0.0.0/0` without TLS and egress is unrestricted; restrict `allowed_http_cidr` and add HTTPS before production use. `aws_sns_topic.alerts` does not configure KMS encryption at rest.
- **Missing data behavior**: Alarms use `treat_missing_data = "notBreaching"` to prevent false alerts while CloudWatch Agent installs at boot; tradeoff is that silent agent failure will not trigger `disk_high`, `mem_high`, or `nginx_down`.
- **Logs**: Log groups (`/ec2/<project>-<env>/nginx-error` and `/ec2/<project>-<env>/cloud-init-output`) are pre-created in `modules/compute` before EC2 boots so retention (`var.log_retention_days`, default `14`) is enforced without race conditions and `terraform destroy` removes them cleanly.
- **CI checks**: `.github/workflows/terraform-ci.yml` runs `terraform fmt`, `validate`, `tflint`, and Trivy. Secret scanning fails the build on leaked credentials; misconfiguration scanning runs advisory-only to document intentional dev defaults (HTTP :80, unrestricted egress, unencrypted SNS).
- **Detailed monitoring cost**: `monitoring = true` enables 1-minute EC2 metrics (paid add-on, required for `period = 60` on `cpu_high`). Always run `terraform destroy` when finished.
- **State management**: This repo uses local state (with workspaces for multi-env separation); use an S3 remote backend with `use_lockfile = true` for team or production use.

## KPI Results

Measured on `dev` (`ap-south-1`, `t3.micro`, instance `i-0f3fbfd49088ff9ac`) during the initial 3-alarm / 4-widget run (see [`docs/kpi-results.md`](docs/kpi-results.md)). Re-run an apply/verify pass to record `mem_high`, `nginx_down`, and CloudWatch Logs proof after Tier 2 upgrades:

| KPI | Measured Value | Notes |
| --- | --- | --- |
| Provisioning Time | `init`: **2.35 s**, `apply`: **35.24 s** (~37.6 s total) | Recorded from [`docs/kpi-results.md`](docs/kpi-results.md). |
| Alarm Response Time | **3 min 47 s** (load start to email) | Real CPU load test (`5b`). Two consecutive 60s datapoints breached `> 70%`: `99.65%` (`08:18 UTC`) and `100.0%` (`08:19 UTC`); alarm entered `ALARM` at `08:20:55 UTC`. |
| Configuration Drift Incidents | **0** (exit code `0`) | Verified with `terraform plan -detailed-exitcode` (recorded in [`docs/kpi-results.md`](docs/kpi-results.md)). |
| Resource Utilization | CPU: `0.69%–0.77%` idle (`41.41%` boot, `99.65%–100%` load)<br>Disk (`/`): `23.295%`<br>Memory: `23.4%–25.36%`<br>Network: `6.86–15.11 KB` idle (`~3.225 MB` peak) | Observed in `docs/cloudwatch-dashboard.png`, `docs/alarm-cpu-high.png`, `docs/alarm-disk-high.png`, and `docs/cpu-recovery.png`. |
