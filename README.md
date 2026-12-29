# AWS ECS Fargate platform with Terraform and GitHub Actions

A small web app on AWS ECS Fargate behind an Application Load Balancer, built with
reusable Terraform modules and deployed by GitHub Actions. The pipeline signs in to AWS
with OIDC (no stored keys), scans the container image and the Terraform code, and only
deploys from the main branch.

The app is a static nginx page. The point of the project is the platform around it.

## Architecture

```mermaid
flowchart LR
    dev[Developer] -->|pull request / merge| gh[GitHub Actions]

    subgraph ci[Pipeline]
        gh --> checks[fmt, validate, terraform test]
        gh --> checkov[Checkov scan]
        gh --> build[Docker build]
        build --> trivy[Trivy scan]
    end

    gh -->|OIDC, short-lived credentials| iam[IAM roles<br/>plan / apply]
    trivy -->|push on main| ecr[(ECR)]
    iam --> tf[Terraform plan / apply]
    tf --> state[(S3 state<br/>with lock file)]

    subgraph aws[AWS account, eu-west-1]
        subgraph vpc[VPC, 2 AZs]
            alb[Application Load Balancer<br/>public subnets]
            ecs[ECS Fargate service<br/>autoscaling 1-3 tasks]
        end
        cw[CloudWatch<br/>logs, alarms, dashboard]
        sns[SNS alarm topic]
        s3logs[(S3 ALB access logs)]
    end

    user[Visitor] -->|HTTP 80| alb
    alb -->|port 8080| ecs
    ecs -->|pull image| ecr
    ecs --> cw
    alb --> s3logs
    cw --> sns
    tf --> aws
```

## Screenshots from a real deploy

Taken from a deploy of this repository to a personal AWS account in eu-west-1 in
December 2026. The stack was destroyed afterwards, so the address in them no longer works.

The pipeline run that built the image, scanned it and applied Terraform:

![GitHub Actions run with every job passing](docs/images/ci-run.png)

The site served by nginx on Fargate, behind the load balancer, and its health check:

![The demo page in a browser](docs/images/live-site.png)

![The /health endpoint returning ok](docs/images/health.png)

The CloudWatch dashboard from `modules/monitoring`, with all six alarms OK:

![CloudWatch dashboard with ECS, load balancer and alarm widgets](docs/images/dashboard.png)

## What each part shows

| Part | Where | What it shows |
|------|-------|---------------|
| Terraform modules | `modules/` | Network, ALB, ECR, ECS service and monitoring as separate modules with inputs, outputs and validation |
| Environments | `environments/dev` | An environment that only wires modules together. Another environment would be a new folder with different values |
| Remote state | `environments/dev/versions.tf` | S3 backend with `use_lockfile`, so no DynamoDB table is needed for locking |
| Bootstrap | `bootstrap/` | One-time setup: state bucket, ECR repository, GitHub OIDC provider and two IAM roles |
| Least privilege | `bootstrap/iam.tf`, `modules/ecs-service` | Pull requests get a read-only role. Only `main` can assume the apply role, which is limited to one region and to names that start with the project prefix. The task execution role can pull from one repository and write to one log group. The app's own task role has no permissions |
| CI/CD | `.github/workflows/ci.yml` | Plan on pull requests, apply on merge to main, image build and push |
| Image scan | `ci.yml`, Trivy | The build fails on HIGH or CRITICAL vulnerabilities that have a fix |
| Code scan | `.checkov.yaml`, Checkov | Scans Terraform, the Dockerfile and the workflows. Every exception has a written reason next to the resource |
| Tests | `**/tests/*.tftest.hcl` | `terraform test` with a mocked AWS provider, so it runs in CI with no AWS account |
| Container hardening | `app/`, `modules/ecs-service` | Alpine with patched packages on every build, non-root nginx, read-only root filesystem, health checks in the image and the task definition |
| Safe deploys | `modules/ecs-service` | Rolling deploy, the ECS deployment circuit breaker rolls back failed releases, and the apply waits until the service is stable |
| Autoscaling | `modules/ecs-service` | Target tracking on CPU and memory |
| Monitoring | `modules/monitoring` | Alarms for CPU, memory, no healthy tasks, 5xx errors and p95 latency, an SNS topic for notifications, and a CloudWatch dashboard |
| Grafana | `grafana/`, `docs/grafana.md` | Optional Grafana dashboard that reads the same CloudWatch metrics |
| Post-deploy audit | `ci.yml` | After each apply, [ecs-health-checker](https://github.com/lv0908/ecs-health-checker) scans the running service read-only and adds its report to the run summary. It never fails the pipeline |
| Network logs | `modules/network`, `modules/alb` | VPC flow logs and ALB access logs, both with retention limits |

## Repository layout

```
.
├── app/                    nginx site and Dockerfile
├── bootstrap/              one-time setup, run from your machine
├── environments/dev/       the dev environment (uses the modules)
├── modules/
│   ├── network/            VPC, subnets, routes, optional NAT, flow logs
│   ├── alb/                load balancer, target group, listeners, access log bucket
│   ├── ecr/                container registry with lifecycle rules
│   ├── ecs-service/        cluster, task definition, service, IAM, autoscaling
│   └── monitoring/         alarms, SNS topic, dashboard
├── grafana/                optional local Grafana
├── scripts/                helper Bash scripts
└── .github/workflows/      ci.yml and destroy.yml
```

## Design choices

**No NAT gateway by default.** A NAT gateway costs about 35 USD a month, which is
most of the bill for a demo. By default the tasks run in public subnets with a public IP
so they can pull from ECR, but their security group only accepts traffic from the load
balancer. Set `enable_nat_gateway = true` to move the tasks into private subnets behind
one NAT gateway. Production would use a NAT gateway per AZ or VPC endpoints.

**HTTP only by default.** HTTPS needs a domain and an ACM certificate. Set
`certificate_arn` and the ALB serves HTTPS with a TLS 1.2+ policy and redirects HTTP to HTTPS.

**Image tag from the app folder.** The image tag is the git hash of `app/`, not the
commit. A change to Terraform only doesn't build a new image or restart the tasks.
ECR tags are immutable, so the pipeline skips the push when the tag already exists.

**ECR lives in bootstrap.** The pipeline has to push an image before the first apply of
the environment, so the repository is created once, outside the environment.

**Checkov fails on every finding.** The free version of Checkov doesn't report
severities, so it can't fail only on HIGH and CRITICAL. Instead every failed check stops
the pipeline, and accepted exceptions are written as `#checkov:skip` comments with a
reason, next to the resource they apply to. Most are cost trade-offs for a demo
(WAF, KMS keys, long log retention, S3 replication).

**Trivy ignores unfixed issues.** `--ignore-unfixed` fails the build only on
vulnerabilities that have a fixed version, because nothing can be done about the rest
until the base image is updated.

## Prerequisites

- An AWS account you can use for testing (not a work account)
- AWS CLI v2, signed in. IAM Identity Center works: `aws sso login --profile my-sandbox`
- Terraform 1.10 or newer
- A GitHub repository for this code
- Optional: the GitHub CLI (`gh`) and `jq` for the helper scripts, Docker to build the image locally

## Deploy

### 1. Bootstrap (once, from your machine)

```bash
export AWS_PROFILE=my-sandbox
cd bootstrap
terraform init
terraform apply -var "github_owner=<your GitHub user>" -var "github_repo=<repository name>"
```

This creates the state bucket, the ECR repository, the GitHub OIDC provider and the two
IAM roles. If the account already has a GitHub OIDC provider, add
`-var "create_oidc_provider=false"`.

The roles trust only this repository's `main` branch and pull requests. For
repositories created after 15 July 2026, GitHub puts the numeric owner and repository
IDs in the OIDC subject (`repo:OWNER@OWNER_ID/REPO@REPO_ID:...`), so a new repository
that reuses the name can't assume the roles. Set `github_owner_id` and `github_repo_id`
for your own fork (`gh api repos/OWNER/REPO --jq '{id, owner_id: .owner.id}'`), or set
both to `null` for a repository that still uses the older `repo:OWNER/REPO:...` subject.

In a new AWS account the first apply can fail on the ECR repository with a KMS
"key does not exist" error. AWS creates the `aws/ecr` managed key on first use and it
takes a moment to be ready, so run `terraform apply` again.

Bootstrap keeps its state on your machine (`bootstrap/terraform.tfstate`, which is
ignored by git). Keep that file until you destroy the bootstrap stack.

### 2. Add the repository variables in GitHub

From the repository root:

```bash
./scripts/set-github-variables.sh <owner>/<repo>
```

Or add them by hand under **Settings > Secrets and variables > Actions > Variables**,
using the values from `terraform -chdir=bootstrap output github_variables`:

| Variable | Value |
|----------|-------|
| `AWS_REGION` | `eu-west-1` |
| `TF_STATE_BUCKET` | state bucket name |
| `ECR_REPOSITORY` | ECR repository name |
| `AWS_PLAN_ROLE_ARN` | plan role ARN |
| `AWS_APPLY_ROLE_ARN` | apply role ARN |

None of these is a secret. There are no AWS keys in GitHub.

### 3. Push to main

The `ci` workflow runs the checks, builds and scans the image, pushes it to ECR and
applies Terraform. The app URL is shown in the run summary, and in:

```bash
terraform -chdir=environments/dev output app_url
```

The first apply takes about 5 minutes, mostly the load balancer and the ECS service
becoming healthy.

### Pipeline

| Step | Pull request | Push to main |
|------|--------------|--------------|
| `terraform fmt`, `validate`, `test` | yes | yes |
| Checkov | yes | yes |
| Docker build and Trivy scan | yes | yes |
| Push image to ECR | no | yes |
| `terraform plan` | yes, plan role, shown in the run summary | yes |
| `terraform apply` | no | yes, apply role |
| [ecs-health-checker](https://github.com/lv0908/ecs-health-checker) audit, report only | no | yes, after the apply |

Until the repository variables are set, the AWS steps are skipped and only the checks,
the build and the scan run. Pull requests from forks get no AWS credentials, because GitHub doesn't give fork runs
an OIDC token.

## Run Terraform locally

```bash
export AWS_PROFILE=my-sandbox
cd environments/dev
terraform init -backend-config="bucket=<state bucket>"
terraform plan -var "image_tag=<a tag that exists in ECR>"
```

The offline tests need no AWS account:

```bash
terraform -chdir=modules/network init && terraform -chdir=modules/network test
terraform -chdir=environments/dev init -backend=false && terraform -chdir=environments/dev test
```

## Cost

Rough monthly cost in eu-west-1 if left running all month, at on-demand prices.
Check the [AWS Pricing Calculator](https://calculator.aws/) for current prices.

| Item | About USD / month |
|------|-------------------|
| Application Load Balancer (hourly charge plus low traffic) | 19 |
| Fargate, 1 task, 0.25 vCPU and 0.5 GB | 9 |
| Public IPv4 addresses (2 for the ALB, 1 for the task) | 11 |
| CloudWatch alarms, dashboard, logs | 1 to 4 |
| ECR and S3 storage | under 1 |
| **Total, default settings** | **about 40** |
| NAT gateway, if `enable_nat_gateway = true` | add about 35, plus data |

That is about 1.30 USD a day, so for a demo it makes sense to deploy, test and destroy it
the same day. `use_fargate_spot = true` cuts the Fargate part by about 70%.

## Destroy

1. In GitHub, run the **destroy** workflow (Actions > destroy > Run workflow) and type
   `destroy`. This removes everything in `environments/dev`.
2. Then remove the bootstrap stack from your machine:

   ```bash
   cd bootstrap
   terraform destroy -var "github_owner=<your GitHub user>" -var "github_repo=<repository name>"
   ```

Or do both from your machine with `./scripts/destroy-all.sh`.

`allow_force_destroy` is `true` in bootstrap so the state bucket and ECR repository are
deleted even when they still hold files. Set it to `false` for anything that isn't a demo.

## Not included, on purpose

These are left out to keep the cost and size down. Each is a small change:

- HTTPS with a real domain (Route 53 or another DNS provider, plus ACM)
- AWS WAF on the load balancer
- VPC endpoints for ECR, S3 and CloudWatch Logs instead of public IPs or NAT
- Customer managed KMS keys for logs, state and SNS
- Separate AWS accounts per environment
- A manual approval before apply, using GitHub environments (note that this changes the OIDC subject the apply role trusts)
- GitHub Actions pinned to commit SHAs. Dependabot (`.github/dependabot.yml`) keeps the action, provider and base image versions up to date

## License

MIT. See [LICENSE](LICENSE).
