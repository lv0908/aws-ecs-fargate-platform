# Two roles for GitHub Actions:
#   plan  - assumed by pull request runs. Read-only, plus the state lock file.
#   apply - assumed only by runs on the main branch. Can change resources
#           whose names start with the project name.
#
# The role names start with "github-" so they don't match the project prefix,
# which stops the pipeline from editing its own permissions.

locals {
  prefix        = var.project
  region        = var.aws_region
  account       = local.account_id
  region_scoped = { test = "StringEquals", variable = "aws:RequestedRegion", values = [var.aws_region] }
}

# Trust policies
data "aws_iam_policy_document" "plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${local.repo_path}:pull_request"]
    }
  }
}

data "aws_iam_policy_document" "apply_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${local.repo_path}:ref:refs/heads/main"]
    }
  }
}

# Shared read permissions, used by both roles
# Describe and List calls mostly do not support resource-level permissions,
# so they use "*" and are limited to one region instead.
data "aws_iam_policy_document" "read" {
  statement {
    sid = "DescribeInRegion"
    actions = [
      "ec2:Describe*",
      "elasticloadbalancing:Describe*",
      "ecs:Describe*",
      "ecs:List*",
      "logs:Describe*",
      "logs:ListTagsForResource",
      "logs:ListTagsLogGroup",
      "cloudwatch:Describe*",
      "cloudwatch:Get*",
      "cloudwatch:List*",
      "application-autoscaling:Describe*",
      "application-autoscaling:ListTagsForResource",
      "ecr:DescribeRepositories",
      "sns:GetTopicAttributes",
      "sns:GetSubscriptionAttributes",
      "sns:ListSubscriptionsByTopic",
      "sns:ListTagsForResource",
    ]
    resources = ["*"]

    condition {
      test     = local.region_scoped.test
      variable = local.region_scoped.variable
      values   = local.region_scoped.values
    }
  }

  statement {
    sid       = "WhoAmI"
    actions   = ["sts:GetCallerIdentity"]
    resources = ["*"]
  }

  statement {
    sid = "ReadProjectRoles"
    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
    ]
    resources = ["arn:aws:iam::${local.account}:role/${local.prefix}-*"]
  }

  statement {
    sid     = "ReadProjectBuckets"
    actions = ["s3:Get*", "s3:List*"]
    resources = [
      "arn:aws:s3:::${local.prefix}-*-alb-logs-${local.account}",
      "arn:aws:s3:::${local.prefix}-*-alb-logs-${local.account}/*",
    ]
  }

  # The environment reads the ECR repository with a data source, which also
  # lists its tags.
  statement {
    sid       = "ReadProjectRepositoryTags"
    actions   = ["ecr:ListTagsForResource"]
    resources = [module.ecr.repository_arn]
  }

  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "ReadState"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }

  # Terraform writes a .tflock file next to the state while it runs.
  statement {
    sid       = "StateLockFile"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*.tflock"]
  }
}

# Write permissions for the apply role
# Create calls for VPCs, load balancers, ECS and autoscaling cannot be limited
# by name before the resource exists, so they are limited to one region.
# IAM, S3, SNS, logs and alarms are limited to names that start with the project prefix.
data "aws_iam_policy_document" "apply" {
  statement {
    sid    = "NetworkInRegion"
    effect = "Allow"
    actions = [
      "ec2:CreateVpc", "ec2:DeleteVpc", "ec2:ModifyVpcAttribute",
      "ec2:CreateSubnet", "ec2:DeleteSubnet", "ec2:ModifySubnetAttribute",
      "ec2:CreateInternetGateway", "ec2:DeleteInternetGateway",
      "ec2:AttachInternetGateway", "ec2:DetachInternetGateway",
      "ec2:CreateRouteTable", "ec2:DeleteRouteTable",
      "ec2:CreateRoute", "ec2:DeleteRoute", "ec2:ReplaceRoute",
      "ec2:AssociateRouteTable", "ec2:DisassociateRouteTable",
      "ec2:AllocateAddress", "ec2:ReleaseAddress", "ec2:DisassociateAddress",
      "ec2:CreateNatGateway", "ec2:DeleteNatGateway",
      "ec2:CreateSecurityGroup", "ec2:DeleteSecurityGroup",
      "ec2:AuthorizeSecurityGroupIngress", "ec2:AuthorizeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress", "ec2:RevokeSecurityGroupEgress",
      "ec2:ModifySecurityGroupRules", "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
      "ec2:CreateFlowLogs", "ec2:DeleteFlowLogs",
      "ec2:CreateTags", "ec2:DeleteTags",
    ]
    resources = ["*"]

    condition {
      test     = local.region_scoped.test
      variable = local.region_scoped.variable
      values   = local.region_scoped.values
    }
  }

  statement {
    sid = "LoadBalancingEcsAutoscalingInRegion"
    actions = [
      "elasticloadbalancing:*",
      "ecs:*",
      "application-autoscaling:*",
    ]
    resources = ["*"]

    condition {
      test     = local.region_scoped.test
      variable = local.region_scoped.variable
      values   = local.region_scoped.values
    }
  }

  statement {
    sid     = "ProjectLogGroups"
    actions = ["logs:*"]
    resources = [
      "arn:aws:logs:${local.region}:${local.account}:log-group:/ecs/${local.prefix}-*",
      "arn:aws:logs:${local.region}:${local.account}:log-group:/vpc/${local.prefix}-*",
    ]
  }

  statement {
    sid = "ProjectAlarmsAndDashboards"
    actions = [
      "cloudwatch:PutMetricAlarm",
      "cloudwatch:DeleteAlarms",
      "cloudwatch:TagResource",
      "cloudwatch:UntagResource",
      "cloudwatch:PutDashboard",
      "cloudwatch:DeleteDashboards",
      "cloudwatch:GetDashboard",
    ]
    resources = [
      "arn:aws:cloudwatch:${local.region}:${local.account}:alarm:${local.prefix}-*",
      "arn:aws:cloudwatch::${local.account}:dashboard/${local.prefix}-*",
    ]
  }

  # Target tracking scaling policies create and delete their own alarms, named
  # "TargetTracking-service/<cluster>/<service>-...". Application Auto Scaling
  # checks that the caller may manage those alarms, so the apply role needs this.
  statement {
    sid = "TargetTrackingAlarms"
    actions = [
      "cloudwatch:PutMetricAlarm",
      "cloudwatch:DeleteAlarms",
    ]
    resources = [
      "arn:aws:cloudwatch:${local.region}:${local.account}:alarm:TargetTracking-service/${local.prefix}-*",
    ]
  }

  statement {
    sid       = "ProjectTopics"
    actions   = ["sns:*"]
    resources = ["arn:aws:sns:${local.region}:${local.account}:${local.prefix}-*"]
  }

  statement {
    sid     = "ProjectLogBuckets"
    actions = ["s3:*"]
    resources = [
      "arn:aws:s3:::${local.prefix}-*-alb-logs-${local.account}",
      "arn:aws:s3:::${local.prefix}-*-alb-logs-${local.account}/*",
    ]
  }

  statement {
    sid = "ProjectRoles"
    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:UpdateRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
    ]
    resources = ["arn:aws:iam::${local.account}:role/${local.prefix}-*"]
  }

  statement {
    sid       = "PassProjectRolesToEcsAndFlowLogs"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${local.account}:role/${local.prefix}-*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com", "vpc-flow-logs.amazonaws.com"]
    }
  }

  statement {
    sid       = "ServiceLinkedRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values = [
        "ecs.amazonaws.com",
        "elasticloadbalancing.amazonaws.com",
        "ecs.application-autoscaling.amazonaws.com",
      ]
    }
  }

  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PushToProjectRepository"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [module.ecr.repository_arn]
  }

  statement {
    sid       = "WriteState"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }
}

# Roles
resource "aws_iam_role" "plan" {
  name                 = "github-${var.project}-plan"
  description          = "Assumed by GitHub Actions on pull requests to run terraform plan."
  assume_role_policy   = data.aws_iam_policy_document.plan_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "plan_read" {
  name   = "read"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.read.json
}

resource "aws_iam_role" "apply" {
  name                 = "github-${var.project}-apply"
  description          = "Assumed by GitHub Actions on the main branch to push images and run terraform apply."
  assume_role_policy   = data.aws_iam_policy_document.apply_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "apply_read" {
  name   = "read"
  role   = aws_iam_role.apply.id
  policy = data.aws_iam_policy_document.read.json
}

resource "aws_iam_role_policy" "apply_write" {
  name   = "write"
  role   = aws_iam_role.apply.id
  policy = data.aws_iam_policy_document.apply.json
}
