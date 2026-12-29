locals {
  name            = "${var.project}-${var.environment}"
  container_port  = 8080
  repository_name = coalesce(var.ecr_repository_name, "${var.project}-app")
}

# The ECR repository is created once in bootstrap, so the pipeline can push
# an image before this environment exists.
data "aws_ecr_repository" "app" {
  name = local.repository_name
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  cidr_block         = "10.20.0.0/16"
  az_count           = 2
  enable_nat_gateway = var.enable_nat_gateway
  enable_flow_logs   = true
}

module "alb" {
  source = "../../modules/alb"

  name              = local.name
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.public_subnet_ids
  container_port    = local.container_port
  health_check_path = "/health"
  ingress_cidrs     = var.allowed_cidrs
  certificate_arn   = var.certificate_arn
}

module "service" {
  source = "../../modules/ecs-service"

  name                  = local.name
  vpc_id                = module.network.vpc_id
  subnet_ids            = module.network.app_subnet_ids
  assign_public_ip      = module.network.tasks_need_public_ip
  alb_security_group_id = module.alb.security_group_id
  target_group_arn      = module.alb.target_group_arn
  ecr_repository_arn    = data.aws_ecr_repository.app.arn
  container_image       = "${data.aws_ecr_repository.app.repository_url}:${var.image_tag}"
  container_port        = local.container_port

  environment = {
    APP_ENV = var.environment
  }

  cpu              = 256
  memory           = 512
  desired_count    = 1
  min_capacity     = 1
  max_capacity     = 3
  use_fargate_spot = var.use_fargate_spot

  # The target group has to be attached to a listener before the service can use it.
  depends_on = [module.alb]
}

module "monitoring" {
  source = "../../modules/monitoring"

  name                    = local.name
  cluster_name            = module.service.cluster_name
  service_name            = module.service.service_name
  alb_arn_suffix          = module.alb.alb_arn_suffix
  target_group_arn_suffix = module.alb.target_group_arn_suffix
  log_group_name          = module.service.log_group_name
  alarm_email             = var.alarm_email
}
