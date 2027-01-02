# Operations Runbook

Alarm reference, testing procedures, drift checks, troubleshooting, and security/cost notes for the EC2 monitoring stack.

## Verify

1. Inspect Terraform outputs:

   ```powershell
   terraform output
   ```

2. Open `web_url` (`http://<public_ip>`) and confirm nginx serves `ec2-monitoring - dev`.
3. Wait ~5 minutes after apply for CloudWatch Agent to publish custom metrics, then open **CloudWatch > Dashboards > `ec2-monitoring-dev-dashboard`** (default region `ap-south-1`). The exported dashboard JSON is in [`dashboard.json`](dashboard.json).
4. Open **CloudWatch > Alarms > All alarms** and confirm all 7 alarms show green **OK** (`cpu-high`, `disk-high`, `mem-high`, `nginx-down`, `http-health-failed`, `status-check-system`, `status-check-instance`), and confirm **CloudWatch > Log groups** contains `/ec2/ec2-monitoring-dev/nginx-error` and `/ec2/ec2-monitoring-dev/cloud-init-output`.

   ![CloudWatch Alarms Overview](alarms-overview.png)

## Alarms

All alarms notify the `ec2-monitoring-dev-alerts` SNS topic on both `ALARM` and `OK` transitions.

| Alarm Name | Namespace / Metric | Threshold | Window | Action When Triggered |
| --- | --- | --- | --- | --- |
| `ec2-monitoring-dev-cpu-high` | `AWS/EC2` `CPUUtilization` (`Average`) | `> 70%` (`var.cpu_threshold`) | 2 x 60s | Inspect running processes via SSM (`top` / `htop`), stop runaway jobs, or scale instance type. |
| `ec2-monitoring-dev-disk-high` | `CWAgent` `disk_used_percent` (`Average`, `/`) | `> 80%` (`var.disk_threshold`) | 2 x 60s | Check disk usage (`df -h`, `du -sh /*`), prune logs/temp files, or grow `root_volume_size`. |
| `ec2-monitoring-dev-mem-high` | `CWAgent` `mem_used_percent` (`Average`) | `> 80%` (`var.mem_threshold`) | 2 x 60s | Inspect memory usage via SSM (`free -h`, `ps aux --sort=-%mem`), restart leaking services, or scale instance type. |
| `ec2-monitoring-dev-nginx-down` | `CWAgent` `procstat_lookup_pid_count` (`Minimum`, `exe=nginx`, `pid_finder=native`) | `< 1` | 2 x 60s | Check `systemctl status nginx` and `/ec2/ec2-monitoring-dev/nginx-error` logs, fix config errors, and restart nginx. (`treat_missing_data = breaching`) |
| `ec2-monitoring-dev-http-health-failed` | `Custom/EC2Web` `HttpHealthCheck` (`Minimum`) | `< 1` | 2 x 60s | Confirm nginx serves HTTP `200` on `http://localhost/` and check `systemctl status http-health-check.timer`. (`treat_missing_data = breaching`) |
| `ec2-monitoring-dev-status-check-system` | `AWS/EC2` `StatusCheckFailed_System` (`Maximum`) | `> 0` | 2 x 60s | Triggers automatic EC2 `recover` action + SNS email (**configured, not verified**). |
| `ec2-monitoring-dev-status-check-instance` | `AWS/EC2` `StatusCheckFailed_Instance` (`Maximum`) | `> 0` | 2 x 60s | Triggers automatic EC2 `reboot` action + SNS email (**configured, not verified**). |

Individual alarm views from the initial dev verification run:

![CPU High Alarm](alarm-cpu-high.png)
![Disk High Alarm](alarm-disk-high.png)
![Status Check Failed Alarm](alarm-status-check-failed.png)

## Test Alarms

### Real CPU Load Test (SSM Session Manager)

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

![CPU Load Spike on Dashboard](cpu-load-spike.png)
![SNS Alarm Email](sns-alarm-email.png)
![Dashboard After Recovery](cpu-recovery.png)

### Quick Notification Test (`set-alarm-state`)

To verify the `Alarm -> SNS -> Email` path without generating CPU load:

```powershell
aws cloudwatch set-alarm-state --region ap-south-1 --alarm-name ec2-monitoring-dev-cpu-high --state-value ALARM --state-reason "Testing SNS email delivery"
```

CloudWatch re-evaluates real CPU every 60 seconds and automatically resets the alarm to `OK` within ~1–3 minutes. To reset immediately instead:

```powershell
aws cloudwatch set-alarm-state --region ap-south-1 --alarm-name ec2-monitoring-dev-cpu-high --state-value OK --state-reason "Manual reset after test"
```

### Nginx Down & HTTP Health Test

1. Connect via **Session Manager** and stop nginx:

   ```bash
   sudo systemctl stop nginx
   ```

2. Wait 2–4 minutes until both `ec2-monitoring-dev-nginx-down` and `ec2-monitoring-dev-http-health-failed` send SNS alert emails.
3. Restart nginx and confirm recovery:

   ```bash
   sudo systemctl start nginx
   ```

To verify `http-health-check` catches a broken response while nginx stays running, temporarily return HTTP `500` from nginx (then revert and reload). To verify silent agent failure detection, temporarily stop `amazon-cloudwatch-agent` and confirm `nginx-down` alarms.

### Disk Usage Test

Check free space first (`df -h /`). Never fill the 8 GiB root volume to 100%, because doing so can break SSM and nginx. Create a temporary file sized to push usage around ~85%, wait for the alert, then delete it with `sudo rm -f /tmp/filltest`.

## Drift Check

```powershell
terraform workspace select dev
terraform plan -detailed-exitcode -var-file=envs/dev.tfvars
echo "Exit code: $LASTEXITCODE"
```

- `0` — No drift detected.
- `1` — Error running plan.
- `2` — Drift detected outside Terraform.

Because `aws_instance.web` sets `lifecycle { ignore_changes = [ami] }`, new Amazon Linux 2023 releases do not trigger false drift or unintended instance replacement. Note: this config uses standalone security group rule resources (`aws_vpc_security_group_ingress_rule` / `egress_rule`), so an **extra** rule added manually in the console will not appear in `terraform plan`. Test drift against a managed attribute such as the EC2 `Name` tag instead.

## Troubleshooting

- **SSM shows "Not connected"**: Verify the instance has `ec2-monitoring-dev-ec2-profile` attached with `AmazonSSMManagedInstanceCore`, outbound HTTPS (`443`) is allowed in the security group, and the instance has booted into a public subnet with an internet route.
- **Disk, Memory, or Nginx widgets stay empty**: Connect via SSM and inspect the CloudWatch Agent and bootstrap output:

  ```bash
  sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status
  sudo tail -n 50 /var/log/cloud-init-output.log
  ```

- **Log groups look empty in Console**: Confirm the AWS Console region matches `ap-south-1` (Mumbai) and refresh.
- **No alarm email arrives**: Confirm subscription status is **Confirmed** (not `PendingConfirmation`) in **SNS > Topics > `ec2-monitoring-dev-alerts`**, and check spam/junk folders.

## Security & Cost Notes

- **No SSH**: Port 22 is closed. Interactive shell access uses AWS Systems Manager Session Manager.
- **IMDSv2 enforced**: `http_tokens = "required"` disables legacy IMDSv1.
- **Encrypted storage**: Root EBS volume is encrypted `gp3`.
- **Tagging**: `provider.aws.default_tags` applies `Project`, `Environment`, and `ManagedBy = "terraform"` to supported resources; compute, network, IAM, and log group resources also include `Name` tags.
- **No secrets or state in Git**: `.gitignore` excludes `.terraform/`, `*.tfstate`, `*.tfstate.*`, and `*.tfvars` (only `*.tfvars.example` is tracked). `alert_email` is marked `sensitive = true`.
- **Workspace safety**: `aws_instance.web` enforces `terraform.workspace == var.environment` via `lifecycle.precondition`. Always pass `-var-file=envs/<env>.tfvars` and avoid auto-loaded `terraform.tfvars`.
- **Dev-only defaults**: HTTP port 80 is open to `0.0.0.0/0` without TLS and egress is unrestricted; restrict `allowed_http_cidr` and add HTTPS before production use. `aws_sns_topic.alerts` does not configure KMS encryption at rest.
- **EC2 auto-recovery**: `status-check-system` (`ec2:recover`) and `status-check-instance` (`ec2:reboot`) actions are **configured, not verified** in a live AWS failure test.
- **Missing data behavior**: `nginx_down` and `http_health` use `treat_missing_data = "breaching"` so a dead CloudWatch Agent, failed bootstrap, or hung timer raises an alert instead of looking healthy (one boot-time alert is possible before the first datapoints arrive). `disk_high` and `mem_high` keep `notBreaching` to reduce boot noise while the agent initializes.
- **Logs**: Log groups (`/ec2/<project>-<env>/nginx-error` and `/ec2/<project>-<env>/cloud-init-output`) are pre-created in `modules/compute` before EC2 boots so retention (`var.log_retention_days`, default `14`) is enforced without race conditions and `terraform destroy` removes them cleanly.
- **CI checks**: `.github/workflows/terraform-ci.yml` pins all actions to full commit SHAs and runs `terraform fmt`, `validate`, `tflint`, and enforced Trivy `secret` + `misconfig` scans (`exit-code: "1"`). Intentional dev exceptions live in `.trivyignore` with justifications.
- **Detailed monitoring cost**: `monitoring = true` enables 1-minute EC2 metrics (paid add-on, required for `period = 60` on `cpu_high`). Always run `terraform destroy` when finished.
- **State management**: This repo uses local state with workspaces for multi-environment separation.
