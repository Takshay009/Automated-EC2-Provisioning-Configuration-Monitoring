locals {
  name_prefix = "${var.project}-${var.environment}"
}

# Look up the newest Amazon Linux 2023 image
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# IAM role the server will use
resource "aws_iam_role" "ec2" {
  name        = "${local.name_prefix}-ec2-role"
  description = "IAM role for ${local.name_prefix} EC2 instance (SSM Session Manager and CloudWatch Agent)"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  tags = { Name = "${local.name_prefix}-ec2-role" }
}

# Permission 1: send metrics and logs to CloudWatch
resource "aws_iam_role_policy_attachment" "cloudwatch" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

# Permission 2: allow console shell access (no SSH)
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# The wrapper that attaches the role to an instance
resource "aws_iam_instance_profile" "ec2" {
  name = "${local.name_prefix}-ec2-profile"
  role = aws_iam_role.ec2.name
  tags = { Name = "${local.name_prefix}-ec2-profile" }
}

# Pre-create log groups before EC2 boots to enforce retention and avoid race conditions
resource "aws_cloudwatch_log_group" "nginx_error" {
  name              = "/ec2/${local.name_prefix}/nginx-error"
  retention_in_days = var.log_retention_days
  tags              = { Name = "${local.name_prefix}-nginx-error-logs" }
}

resource "aws_cloudwatch_log_group" "cloud_init" {
  name              = "/ec2/${local.name_prefix}/cloud-init-output"
  retention_in_days = var.log_retention_days
  tags              = { Name = "${local.name_prefix}-cloud-init-logs" }
}

resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  monitoring             = true

  user_data = replace(
    templatefile("${path.module}/user_data.sh.tpl", {
      project               = var.project
      environment           = var.environment
      log_group_nginx_error = aws_cloudwatch_log_group.nginx_error.name
      log_group_cloud_init  = aws_cloudwatch_log_group.cloud_init.name
    }),
    "\r\n",
    "\n"
  )
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true
  }

  volume_tags = {
    Name        = "${local.name_prefix}-web-root"
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
  }

  tags = { Name = "${local.name_prefix}-web" }

  lifecycle {
    ignore_changes = [ami]

    precondition {
      condition     = terraform.workspace == var.environment
      error_message = "Terraform workspace '${terraform.workspace}' must match var.environment '${var.environment}'. Select or create the matching workspace first (for example: terraform workspace select -or-create ${var.environment})."
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.cloudwatch,
    aws_iam_role_policy_attachment.ssm,
    aws_cloudwatch_log_group.nginx_error,
    aws_cloudwatch_log_group.cloud_init,
  ]
}