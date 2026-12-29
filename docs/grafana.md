# Grafana with CloudWatch

The CloudWatch dashboard in `modules/monitoring` is the main view. This page shows
two ways to look at the same metrics in Grafana.

## Option 1: Grafana on your own machine (free)

`grafana/` has a Docker Compose file, a CloudWatch data source and a small dashboard
(ECS CPU and memory, requests, 5xx errors, p95 response time).

1. Sign in to AWS on your machine, for example `aws sso login --profile my-sandbox`.
2. Start Grafana:

   ```bash
   cd grafana
   AWS_PROFILE=my-sandbox AWS_REGION=eu-west-1 docker compose up
   ```

3. Open http://localhost:3000 and sign in as `admin` / `admin` (Grafana asks you to change it).
4. Open the **Fargate demo** dashboard and fill in the load balancer and target group
   ARN suffixes at the top. Get them with:

   ```bash
   aws elbv2 describe-load-balancers --names fargate-demo-dev-alb \
     --query 'LoadBalancers[0].LoadBalancerArn' --output text | cut -d: -f6 | sed 's|^loadbalancer/||'
   aws elbv2 describe-target-groups --names fargate-demo-dev-tg \
     --query 'TargetGroups[0].TargetGroupArn' --output text | cut -d: -f6
   ```

Grafana reads `~/.aws` through a read-only mount and uses the AWS SDK credential chain,
so no keys are written into any file. If Grafana can't use your SSO profile directly,
export short-lived credentials into the shell first and start it again:

```bash
eval "$(aws configure export-credentials --profile my-sandbox --format env)"
docker compose up
```

The credentials need only CloudWatch read access (`cloudwatch:GetMetricData`,
`cloudwatch:ListMetrics`, `cloudwatch:DescribeAlarms` and `logs:*` read calls if you add log panels).
The image is pinned to Grafana 13.0.2. Change the tag in `grafana/docker-compose.yml` to move to a newer version.

## Option 2: Amazon Managed Grafana

Amazon Managed Grafana runs Grafana for you and signs users in through IAM Identity Center.
It costs about 9 USD per editor per month, so it is not part of the Terraform here.
To try it:

1. Create a workspace with the `aws_grafana_workspace` resource or in the console,
   with IAM Identity Center as the sign-in method and CloudWatch as a data source.
2. Give your user the Admin or Editor role in the workspace.
3. Import `grafana/dashboards/fargate-demo.json`.
4. Delete the workspace when you are done.
