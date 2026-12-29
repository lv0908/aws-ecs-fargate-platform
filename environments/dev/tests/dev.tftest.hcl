# Offline test of the whole dev stack with a mock AWS provider.
# No account or credentials are needed. Run with:
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-west-1a", "eu-west-1b", "eu-west-1c"]
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "eu-west-1"
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111122223333"
    }
  }

  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.20.0.0/16"
    }
  }

  mock_data "aws_ecr_repository" {
    defaults = {
      arn            = "arn:aws:ecr:eu-west-1:111122223333:repository/fargate-demo-app"
      repository_url = "111122223333.dkr.ecr.eu-west-1.amazonaws.com/fargate-demo-app"
    }
  }

  mock_data "aws_elb_service_account" {
    defaults = {
      arn = "arn:aws:iam::156460612806:root"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_resource "aws_lb" {
    defaults = {
      arn        = "arn:aws:elasticloadbalancing:eu-west-1:111122223333:loadbalancer/app/fargate-demo-dev-alb/0123456789abcdef"
      arn_suffix = "app/fargate-demo-dev-alb/0123456789abcdef"
      dns_name   = "fargate-demo-dev-alb-123456789.eu-west-1.elb.amazonaws.com"
    }
  }

  mock_resource "aws_lb_target_group" {
    defaults = {
      arn        = "arn:aws:elasticloadbalancing:eu-west-1:111122223333:targetgroup/fargate-demo-dev-tg/0123456789abcdef"
      arn_suffix = "targetgroup/fargate-demo-dev-tg/0123456789abcdef"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:eu-west-1:111122223333:log-group:/ecs/fargate-demo-dev"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/fargate-demo-dev-task"
    }
  }

  mock_resource "aws_sns_topic" {
    defaults = {
      arn = "arn:aws:sns:eu-west-1:111122223333:fargate-demo-dev-alarms"
    }
  }

  mock_resource "aws_cloudwatch_metric_alarm" {
    defaults = {
      arn = "arn:aws:cloudwatch:eu-west-1:111122223333:alarm:fargate-demo-dev-alarm"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::fargate-demo-dev-alb-logs-111122223333"
    }
  }
}

variables {
  image_tag = "abc123def456"
}

run "default_stack" {
  command = apply

  assert {
    condition     = startswith(output.app_url, "http://")
    error_message = "Without a certificate the app should be served over HTTP."
  }

  assert {
    condition     = module.service.cluster_name == "fargate-demo-dev"
    error_message = "Resources should be named <project>-<environment>."
  }

  assert {
    condition     = jsondecode(module.service.container_definitions)[0].image == "111122223333.dkr.ecr.eu-west-1.amazonaws.com/fargate-demo-app:abc123def456"
    error_message = "The task should run the image tag passed in."
  }

  assert {
    condition     = jsondecode(module.service.container_definitions)[0].readonlyRootFilesystem == true
    error_message = "The container should have a read-only root filesystem."
  }
}

run "with_nat_and_https" {
  command = plan

  variables {
    enable_nat_gateway = true
    certificate_arn    = "arn:aws:acm:eu-west-1:111122223333:certificate/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = output.app_url == "https://fargate-demo-dev-alb-123456789.eu-west-1.elb.amazonaws.com"
    error_message = "With a certificate the app should be served over HTTPS."
  }
}
