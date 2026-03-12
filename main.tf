terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  
  backend "s3" {
    bucket  = "mizan-terraform-state"
    key     = "k8s-cluster/terraform.tfstate"
    region  = "us-east-1"
    profile = "mizan23"
    encrypt = true
  }

}

provider "aws" {
  region  = "us-east-1"
  profile = "mizan23"
}



# NETWORK MODULE
module "network" {
  source = "./modules/network"
}

# SECURITY MODULE
module "security" {
  source = "./modules/security"
  vpc_id = module.network.vpc_id

  depends_on = [module.network]
}

# KEYPAIR MODULE
module "keypair" {
  source   = "./modules/keypair"
  key_name = "mizan"
}

# COMPUTE MODULE
module "compute" {
  source            = "./modules/compute"
  public_subnet_id  = module.network.public_subnet_id
  private_subnet_id = module.network.private_subnet_id
  security_group_id = module.security.security_group_id
  key_name          = module.keypair.key_name

  depends_on = [
    module.network,
    module.security,
    module.keypair
  ]

}

# terraform destroy -target="module.compute" --auto-approve
# sudo tail -n 100 /var/log/cloud-init-output.log
# terraform import module.keypair.aws_key_pair.k8s_key mizan