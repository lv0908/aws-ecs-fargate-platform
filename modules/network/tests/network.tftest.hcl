# Offline tests: a mock AWS provider, so no account or credentials are needed.
# Run with: terraform init && terraform test

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-west-1a", "eu-west-1b", "eu-west-1c"]
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name = "test"
}

run "no_nat_puts_tasks_in_public_subnets" {
  command = plan

  variables {
    enable_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 0
    error_message = "No NAT gateway should be created when enable_nat_gateway is false."
  }

  assert {
    condition     = output.tasks_need_public_ip == true
    error_message = "Tasks need a public IP when there is no NAT gateway."
  }

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2
    error_message = "Expected 2 public and 2 private subnets by default."
  }

  assert {
    condition     = alltrue([for s in aws_subnet.public : s.map_public_ip_on_launch == false])
    error_message = "Public subnets should not hand out public IPs on their own."
  }
}

run "nat_puts_tasks_in_private_subnets" {
  command = plan

  variables {
    enable_nat_gateway = true
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1
    error_message = "Exactly one NAT gateway should be created."
  }

  assert {
    condition     = output.tasks_need_public_ip == false
    error_message = "Tasks in private subnets should not get a public IP."
  }
}

run "subnet_ranges_do_not_overlap" {
  command = plan

  variables {
    cidr_block = "10.30.0.0/16"
    az_count   = 3
  }

  assert {
    condition     = aws_subnet.public[0].cidr_block == "10.30.0.0/24" && aws_subnet.private[0].cidr_block == "10.30.10.0/24"
    error_message = "Unexpected subnet ranges."
  }

  assert {
    condition     = length(distinct(concat(aws_subnet.public[*].cidr_block, aws_subnet.private[*].cidr_block))) == 6
    error_message = "Subnet ranges should not overlap."
  }
}

run "rejects_one_az" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
