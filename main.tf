provider "aws" {
  region  = "eu-north-1"
  profile = "mizan"
}

#########################
# NETWORK MODULE
#########################

module "network" {
  source = "./modules/network"
}

#########################
# SECURITY MODULE
#########################

module "security" {
  source = "./modules/security"
  vpc_id = module.network.vpc_id
}

#########################
# KEYPAIR MODULE
#########################

module "keypair" {
  source   = "./modules/keypair"
  key_name = "mizan-sa-east-1"
}

#########################
# COMPUTE MODULE
#########################

module "compute" {
  source            = "./modules/compute"
  public_subnet_id  = module.network.public_subnet_id
  private_subnet_id = module.network.private_subnet_id
  security_group_id = module.security.security_group_id
  key_name          = module.keypair.key_name
}

# terraform destroy -target="module.compute" --auto-approve
# sudo tail -n 100 /var/log/cloud-init-output.log