# Automated EC2 Provisioning, Configuration & Monitoring

Detailed guide and project requirements for the Automated EC2 Provisioning, Configuration & Monitoring analysis.

## Background and Context

Manually launching and configuring EC2 instances through the console does not scale and is not reproducible. Infrastructure as Code (IaC) and basic monitoring are foundational DevOps competencies, covering:

- Reproducible infrastructure provisioning
- Automated server configuration
- Health and resource monitoring

Reference: Unified Mentor — Terraform AWS Provider Documentation.

## Problem Statement

Manual server setup leads to:

- Configuration drift between environments
- No audit trail of infrastructure changes
- No early warning when instances are unhealthy or over-utilized

## Project Objectives

### Primary Objectives

- Provision EC2 infrastructure using IaC
- Automate instance configuration (no manual SSH setup)
- Monitor instance health and resource usage

### Secondary Objectives

- Practice tagging and cost-tracking discipline
- Introduce basic security group hardening
- Build muscle memory for Terraform state management

## Environment & Tech Stack

| Component | Service / Tool |
| --- | --- |
| IaC | Terraform |
| Compute | Amazon EC2 |
| Configuration | User Data scripts or Ansible |
| Monitoring | Amazon CloudWatch (metrics + alarms) |
| Notifications | Amazon SNS |

## Technical Methodology

### Provisioning

- Define VPC, subnet, security group, and EC2 instance in Terraform
- Use variables and outputs for reusability across environments

### Configuration

- Bootstrap the instance via user-data (install web server / app runtime)
- Optionally layer Ansible for post-boot configuration management

### Monitoring & Alerting

- Create CloudWatch alarms for CPU utilization, disk space, and status checks
- Route alarm notifications through SNS (email/Slack webhook)

### Teardown

- Run `terraform destroy` to demonstrate full lifecycle management

## Key Performance Indicators (KPIs)

| KPI Name | Description |
| --- | --- |
| Provisioning Time | Time to go from `terraform apply` to running instance |
| Alarm Response Time | Time from threshold breach to notification |
| Configuration Drift Incidents | Manual changes detected outside Terraform |
| Resource Utilization | CPU/memory/disk trends over time |

## Application / Dashboard Requirements

- CloudWatch dashboard showing CPU, network, and disk metrics
- At least 2 configured alarms with working notifications
- Terraform code organized into reusable modules

## Deliverables and Submission

- Terraform codebase (version-controlled)
- CloudWatch dashboard screenshot/export
- Short runbook: how to provision, monitor, and tear down the environment

## Conclusion

This project builds core IaC and observability fundamentals required before tackling containerized or multi-service architectures.
