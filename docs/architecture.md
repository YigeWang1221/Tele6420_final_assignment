# Architecture Document

> Draft outline. Fill in each section, then export to PDF for submission.

## 1. Overview

<!-- One paragraph: what is deployed and why three tiers. -->

## 2. Architecture diagram

<!-- Replace with an exported diagram (draw.io / Lucidchart) showing VPC, subnets, ALBs, ASG, RDS. -->

```mermaid
flowchart LR
  user([Browser]) -->|HTTP 80| palb[Public ALB]
  subgraph VPC 10.0.0.0/16
    subgraph Public subnets
      palb --> nginx[Nginx EC2]
      nat[NAT Gateway]
    end
    subgraph Private subnets
      ialb[Internal ALB] --> asg[Flask ASG<br/>min 2 / max 6]
      asg -->|3306| rds[(RDS MySQL<br/>capstone)]
    end
    nginx -->|/api/*| ialb
    asg -.->|ansible-pull, pip| nat
  end
```

## 3. Terraform modules

| Module | Resources | Why |
|---|---|---|
| networking | | |
| security | | |
| alb (used twice) | | |
| frontend | | |
| app_asg | | |
| database | | |

State management: <!-- local state file, git-ignored because it contains the RDS password; single operator so no locking needed; backed up manually -->

## 4. Ansible roles

| Role | Runs on | Tasks |
|---|---|---|
| frontend | | |
| app | | |
| db_init | | |

Push vs pull: <!-- why new ASG instances use ansible-pull from cloud-init -->

## 5. Scaling policy

<!-- Simple scaling + 2 CloudWatch alarms: CPU > 8% for 2 min -> +1, CPU < 3% for 2 min -> -1, cooldown 120 s. Why so low (GET /items is light, CSYE6225 measurements), why not target tracking (fixed ~15 min scale-in), grace period, observed timings. -->

## 6. Security

<!-- SG chain, private subnets, DB password in SSM SecureString, IMDSv2. -->

## 7. Assumptions and limitations

- Amazon Linux 2 is required by the spec. It is past its end of standard support, and its newest Python is 3.8.
- One NAT Gateway (single AZ) to save cost.
- HTTP only (no ACM certificate); port 443 is open in the security groups for a future HTTPS listener.
