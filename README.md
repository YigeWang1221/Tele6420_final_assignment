# TELE6420 Capstone: Three-Tier Application with Terraform, Ansible and AWS Auto Scaling

```
Browser ──80──▶ Public ALB ──▶ Nginx EC2 (public subnet)
                                  │  static HTML/JS
                                  └─ /api/* ──▶ Internal ALB ──▶ Flask ASG, min 2 / max 6 (private subnets)
                                                                   └──3306──▶ RDS MySQL "capstone" (private subnets)
```

| Tier | What | Configured by |
|---|---|---|
| Frontend | Nginx on EC2 behind the public ALB; serves `frontend/`, proxies `/api/` to the internal ALB | Ansible `roles/frontend` (push) |
| Application | `web-app-flask` (Flask + Gunicorn, systemd) in an Auto Scaling Group scaled by CloudWatch CPU alarms | Ansible `roles/app` through **ansible-pull** on every boot, or push |
| Database | RDS MySQL 8.4, DB `capstone`, table `items` preloaded | Terraform + Ansible `roles/db_init` |

## Repository layout

```
web-app-flask/      Flask API (rewrite of the CSYE6225 Spring Boot webapp) + pytest suite
frontend/           Static HTML/JS served by Nginx
terraform/          Root module + 6 child modules (networking, security, alb, frontend, app_asg, database)
  bootstrap/        One-time S3 bucket for remote state
ansible/            site.yml (push), local_app.yml (ansible-pull), roles/{frontend,app,db_init}
scripts/            generate_inventory.py, load_test.py, watch_scaling.sh
docs/               Architecture document, reflection, evidence
```

## Prerequisites

- AWS account and AWS CLI v2 credentials (`aws sts get-caller-identity` works)
- Terraform >= 1.10, Ansible (ansible-core 2.15 to 2.17 recommended), Python 3.8+
- An EC2 key pair in the target region
- This repository pushed to a **public** Git repo: new ASG instances `ansible-pull` it

## 1. Run the Flask app locally (optional)

```bash
cd web-app-flask
python -m pip install -r requirements-dev.txt
python -m pytest -q
DATABASE_URL=sqlite:///local.db flask --app wsgi init-db
DATABASE_URL=sqlite:///local.db flask --app wsgi run
curl http://127.0.0.1:5000/items
```

## 2. Provision with Terraform

```bash
# one-time: state bucket
cd terraform/bootstrap
terraform init && terraform apply -var="bucket_name=<unique-bucket-name>"

# main stack
cd ..
cp backend.hcl.example backend.hcl          # fill in the bucket
cp terraform.tfvars.example terraform.tfvars # fill in IP, key pair, repo URL
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan | tee ../docs/evidence/terraform-plan.log
terraform apply tfplan | tee ../docs/evidence/terraform-apply.log
terraform output
```

The Flask instances configure themselves: cloud-init installs Python 3.8, Git and Ansible, then runs
`ansible-pull ... ansible/local_app.yml`. Progress is logged in `/var/log/capstone-bootstrap.log` on each instance.

## 3. Configure with Ansible

```bash
python3 scripts/generate_inventory.py --key ~/.ssh/<key>.pem   # writes ansible/inventory/hosts.ini
cd ansible
ansible all -m ping
ansible-playbook site.yml | tee ../docs/evidence/ansible-site.log
```

`site.yml` configures Nginx, and also (re)configures the Flask instances that exist now through the Nginx bastion.

Check it works:

```bash
curl http://$(terraform -chdir=terraform output -raw alb_dns_name)/api/items
```

## 4. Load test and scaling evidence

```bash
python -m pip install requests
# terminal 1
scripts/watch_scaling.sh 20
# terminal 2
python3 scripts/load_test.py --url http://<alb-dns>/api/items --concurrency 200 --duration 900
```

Default scaling (CloudWatch alarms, 1-minute periods): average CPU > 8% for 2 minutes adds one instance, then one
more every 120 s cooldown while the alarm stays on; CPU < 3% for 2 minutes removes one instance at a time. Tune it in
`terraform.tfvars` (`scale_out_cpu_percent`, `scale_in_eval_minutes`, ...). Then show the scaled instances in Terraform:

```bash
terraform -chdir=terraform apply -refresh-only -auto-approve
terraform -chdir=terraform output app_instance_ids
```

Screenshots to collect are listed in [docs/evidence/README.md](docs/evidence/README.md).

## 5. Tear down

```bash
cd terraform && terraform destroy
```

NAT Gateway, two ALBs and RDS bill by the hour (about $4 to $5 a day). Destroy the stack after each session.

## API (web-app-flask)

Nginx exposes these under `/api/`, e.g. `GET /api/items`.

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/items` | - | JSON list of item names (required by the spec) |
| GET | `/healthz` | - | Writes a health_check row; 200 / 400 / 405 / 503. ALB health check |
| POST | `/v1/user` | - | Create user (email username, bcrypt password) |
| GET, PUT | `/v1/user/<id>` | Basic | Own account only |
| GET | `/v1/product/<id>` | - | |
| POST | `/v1/product` | Basic | quantity 0-100, unique SKU |
| PUT, PATCH, DELETE | `/v1/product/<id>` | Basic, owner | SKU cannot change |

Every response carries `X-Served-By: <hostname>`, so you can see which ASG instance answered.
