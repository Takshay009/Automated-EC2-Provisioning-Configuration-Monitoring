#!/bin/bash
set -euxo pipefail

dnf install -y nginx amazon-cloudwatch-agent

cat > /usr/share/nginx/html/index.html <<'HTML'
<h1>${project} - ${environment}</h1>
<p>Provisioned and configured automatically by Terraform.</p>
HTML

systemctl enable --now nginx

cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'JSON'
{
  "agent": { "metrics_collection_interval": 60 },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/nginx/error.log",
            "log_group_name": "${log_group_nginx_error}",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC"
          },
          {
            "file_path": "/var/log/cloud-init-output.log",
            "log_group_name": "${log_group_cloud_init}",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC"
          }
        ]
      }
    }
  },
  "metrics": {
    "append_dimensions": { "InstanceId": "$${aws:InstanceId}" },
    "aggregation_dimensions": [["InstanceId"]],
    "metrics_collected": {
      "disk": {
        "measurement": ["used_percent"],
        "resources": ["/"],
        "drop_device": true
      },
      "mem": {
        "measurement": ["mem_used_percent"]
      },
      "procstat": [
        {
          "exe": "nginx",
          "measurement": ["pid_count"]
        }
      ]
    }
  }
}
JSON

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# Real HTTP health check (publishes 1 for HTTP 200, 0 on any error or failed curl)
cat > /usr/local/bin/http-health-check.sh <<'SH'
#!/bin/bash
set -euo pipefail

TOKEN="$(curl -sS --max-time 5 -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60")"
INSTANCE_ID="$(curl -sS --max-time 5 -H "X-aws-ec2-metadata-token: $${TOKEN}" "http://169.254.169.254/latest/meta-data/instance-id")"
REGION="$(curl -sS --max-time 5 -H "X-aws-ec2-metadata-token: $${TOKEN}" "http://169.254.169.254/latest/meta-data/placement/region")"

HTTP_CODE="$(curl -s -o /dev/null -w "%%{http_code}" --max-time 5 "http://localhost/" || true)"
if [ "$${HTTP_CODE}" = "200" ]; then
  VALUE=1
else
  VALUE=0
fi

aws cloudwatch put-metric-data \
  --region "$${REGION}" \
  --namespace "Custom/EC2Web" \
  --metric-name "HttpHealthCheck" \
  --dimensions "InstanceId=$${INSTANCE_ID}" \
  --value "$${VALUE}" \
  --unit "Count"
SH
chmod 755 /usr/local/bin/http-health-check.sh

cat > /etc/systemd/system/http-health-check.service <<'UNIT'
[Unit]
Description=Publish local HTTP health check metric to CloudWatch
After=network-online.target nginx.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/http-health-check.sh
UNIT

cat > /etc/systemd/system/http-health-check.timer <<'TIMER'
[Unit]
Description=Run local HTTP health check every 60 seconds

[Timer]
OnBootSec=30s
OnUnitActiveSec=60s
AccuracySec=1s

[Install]
WantedBy=timers.target
TIMER

systemctl daemon-reload
systemctl enable --now http-health-check.timer
systemctl start http-health-check.service || true
