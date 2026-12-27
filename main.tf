module "network" {
  source      = "./modules/network"
  project     = var.project
  environment = var.environment
}

module "compute" {
  source            = "./modules/compute"
  project           = var.project
  environment       = var.environment
  subnet_id         = module.network.subnet_id
  security_group_id = module.network.security_group_id
}

module "monitoring" {
  source      = "./modules/monitoring"
  project     = var.project
  environment = var.environment
  region      = var.region
  instance_id = module.compute.instance_id
  alert_email = var.alert_email
}