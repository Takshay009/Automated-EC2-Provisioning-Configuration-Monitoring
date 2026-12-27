Purpose: one paragraph and an architecture sketch (VPC → subnet → EC2 → CloudWatch → SNS → email)
Prerequisites: AWS account, IAM user, Terraform, AWS CLI, and how you signed in
Provision: the exact commands (init, plan, apply), the terraform.tfvars values needed, and how to confirm the SNS email
Verify: open the web_url, check alarms and the dashboard
Monitor: what each alarm means, its threshold, and what to do when it fires
Test alarms: the load and disk commands, plus set-alarm-state
Drift check: terraform plan -detailed-exitcode
Tear down: terraform destroy, then confirm in the console
Troubleshooting: for example the SSM "not connected" fix we hit
Security notes: no SSH, SSM access, IMDSv2, encrypted disk, tags, and no secrets in Git
KPI results: your measured numbers