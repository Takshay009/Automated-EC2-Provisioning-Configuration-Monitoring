module "network" {
  source            = "./modules/network"
  project           = var.project
  environment       = var.environment
  vpc_cidr          = var.vpc_cidr
  subnet_cidr       = var.subnet_cidr
  allowed_http_cidr = var.allowed_http_cidr
}

module "compute" {
  source             = "./modules/compute"
  project            = var.project
  environment        = var.environment
  subnet_id          = module.network.subnet_id
  security_group_id  = module.network.security_group_id
  instance_type      = var.instance_type
  root_volume_size   = var.root_volume_size
  log_retention_days = var.log_retention_days
}

module "monitoring" {
  source         = "./modules/monitoring"
  project        = var.project
  environment    = var.environment
  region         = var.region
  instance_id    = module.compute.instance_id
  alert_email    = var.alert_email
  cpu_threshold  = var.cpu_threshold
  disk_threshold = var.disk_threshold
  mem_threshold  = var.mem_threshold
}
