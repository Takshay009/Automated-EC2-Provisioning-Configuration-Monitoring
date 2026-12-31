# KPI & Verification Results

Measured against the `dev` environment in `ap-south-1` (`t3.micro`, instance `i-0f3fbfd49088ff9ac`).

## Summary

| KPI | Measured Value | Verification Method |
| --- | --- | --- |
| Provisioning Time (`terraform init`) | **2.35 s** | Timed CLI run |
| Provisioning Time (`terraform apply`) | **35.24 s** (~37.6 s total with `init`) | Timed CLI run |
| Alarm Response Time | **3 min 47 s** (load start to email) | Real CPU load test (`yes` x2 via SSM Session Manager) |
| Configuration Drift Incidents | **0** (exit code `0`) | `terraform plan -detailed-exitcode` |
| Teardown | **0 remaining resources** (`serial: 118`) | `terraform destroy` |

## CPU Alarm Test Details

- Alarm: `ec2-monitoring-dev-cpu-high` (`CPUUtilization > 70%`, 2 x 60s datapoints)
- Breached datapoints:
  - `2026-12-31 08:18:00 UTC` — `99.65%`
  - `2026-12-31 08:19:00 UTC` — `100.0%`
- Transitioned `OK` -> `ALARM` at `2026-12-31 08:20:55 UTC`
- Email arrived **3 min 47 s** after starting the load ([`sns-alarm-email.png`](sns-alarm-email.png))
- Auto-recovered back to `0.69%` at `2026-12-31 08:22:00 UTC` ([`cpu-recovery.png`](cpu-recovery.png))

## Observed Resource Utilization

| Metric | Observed Range | Source |
| --- | --- | --- |
| CPU (`CPUUtilization`) | `0.69%–0.77%` idle, `41.41%` boot spike, `99.65%–100.0%` load | [`cloudwatch-dashboard.png`](cloudwatch-dashboard.png), [`alarm-cpu-high.png`](alarm-cpu-high.png), [`cpu-recovery.png`](cpu-recovery.png) |
| Disk (`disk_used_percent`, `/`) | `23.295%` | [`alarm-disk-high.png`](alarm-disk-high.png) |
| Memory (`mem_used_percent`) | `23.4%–25.36%` | [`cloudwatch-dashboard.png`](cloudwatch-dashboard.png) |
| Network (`NetworkIn` / `NetworkOut`) | `6.86–15.11 KB` idle, `~3.225 MB` peak | [`cloudwatch-dashboard.png`](cloudwatch-dashboard.png), [`cpu-load-spike.png`](cpu-load-spike.png) |

## Evidence Files

- Web server: [`web-page.png`](web-page.png)
- CloudWatch dashboard: [`cloudwatch-dashboard.png`](cloudwatch-dashboard.png) and [`dashboard.json`](dashboard.json)
- Alarms overview: [`alarms-overview.png`](alarms-overview.png)
- Individual alarms: [`alarm-cpu-high.png`](alarm-cpu-high.png), [`alarm-disk-high.png`](alarm-disk-high.png), [`alarm-status-check-failed.png`](alarm-status-check-failed.png)
- CPU load & recovery: [`cpu-load-spike.png`](cpu-load-spike.png), [`sns-alarm-email.png`](sns-alarm-email.png), [`cpu-recovery.png`](cpu-recovery.png)
