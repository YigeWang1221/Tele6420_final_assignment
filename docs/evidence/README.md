# Evidence checklist

Save logs and screenshots in this folder as you go.

- [ ] `terraform-plan.log`, `terraform-apply.log`
- [ ] `ansible-site.log` (sample Ansible run) and one `/var/log/capstone-bootstrap.log` from an ASG instance (ansible-pull)
- [ ] `curl http://<alb-dns>/api/items` returning JSON (Flask API responding via ALB)
- [ ] Browser screenshot of the frontend page
- [ ] Load test output while it runs
- [ ] ASG metrics graph (EC2 console > Auto Scaling group > Monitoring) showing capacity rising, then falling
- [ ] ASG Activity history: launch events (scale-out) and terminate events (scale-in)
- [ ] Internal ALB target group: all targets healthy after scale-out
- [ ] `terraform output app_instance_ids` after `terraform apply -refresh-only`, at peak and after scale-in
- [ ] CloudWatch alarms `<name>-app-cpu-high` and `<name>-app-cpu-low` going to ALARM and back to OK
