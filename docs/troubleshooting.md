# Troubleshooting and evidence

| Symptom | Check |
|---|---|
| Pipeline not queued | GitHub App installation, YAML path, trigger/pr branches, path exclusions, status checks |
| No hosted agents | Free parallel job eligibility; request grant, don't purchase |
| Unauthorized service connection | Authorize intended pipeline; check external branch control, principal object ID and subscription |
| Terraform 403 | Contributor / role assignment permissions, provider registration, Blob Data Contributor and propagation |
| Failed init | State account/container name, backend scope, WIF env, storage access and firewall, state lease |
| AKS SKU/quota failure | Canada Central SKU availability, CPU quota, 4 vCPU system requirement, node count API restriction. Update NODE_COUNT/NODE_VM_SIZE and replan |
| AKS provisioning role failure | Network identity rights and Azure RBAC propagation; rerun plan after inspection |
| Namespace assignment delay | Wait for RBAC propagation. Rerun infra action=apply if namespace initialization failed after Terraform succeeded |
| Image scan fails | Read image-security report, update vulnerable base/runtime dependency; if a scanner image tag becomes unavailable update to a reviewed release |
| ACR push fails | ACR Basic exists, AcrPush and Reader, registry name and permissions |
| ImagePullBackOff | Confirm digest exists in ACR and kubelet AcrPull is assigned; inspect pod event |
| Sonar coverage missing | Full checkout, automatic analysis off, coverage.xml path, relative coverage source paths |
| Sonar analysis task missing | Install/update SonarQube Cloud extension; verify @4 tasks |
| Stage never starts | Dev result must be Succeeded, DEPLOY_ENABLED=true, environment approval/branch checks |
| Helm chart fails | Namespace exists, RBAC role scoped, Pod Security admission, image, resource quota |
| DAST port-forward fails | AKS user role and namespace authorization, kubelogin Azure CLI session, healthy pod, report port-forward.log |
| DAST reports warnings | Read zap.html; baseline passive findings and contextual lab HTTP limitations. Remediate actual defects; do not disable all warnings |
| Terraform destroy leaves costs | Check lab RG, managed node RG, state storage, other subscriptions and cost reports; inspect state before manual orphan cleanup |

On Mac, after az login, get temporary credentials in a new shell:
```bash
source scripts/aks-login.sh
kubectl get nodes
kubectl -n dev get deploy,pods,svc -o wide
kubectl -n dev describe deployment task-manager
kubectl -n dev logs deployment/task-manager --tail=100
kubectl -n dev get events --sort-by=.lastTimestamp
kubectl -n dev get deployment task-manager -o jsonpath='{.spec.template.spec.containers[0].image}'
echo
kubectl -n stage get deployment task-manager -o jsonpath='{.spec.template.spec.containers[0].image}'
echo
rm -f "$KUBECONFIG"
unset KUBECONFIG
```

For rollback, use a hosted task or install Helm on Mac (`brew install helm`) and authenticate again.
```bash
source scripts/aks-login.sh
helm history task-manager -n dev
# Choose known-good revision from actual history (example revision 1).
helm rollback task-manager 1 -n dev --wait --timeout 5m
kubectl rollout status deployment/task-manager -n dev
rm -f "$KUBECONFIG"
unset KUBECONFIG
```
Only rollback when the previous image still exists. If a failed Stage DAST is found, don't approve production; investigate, fix, build, retest. A healthy rollout can still fail security tests.

Save pipeline test/coverage and CI reports, Sonar dashboard, Terraform plan (redact sensitive data before sharing), artifact listing, SBOM, ACR digest, Dev/Stage version screens, approvals, DAST report and cleanup verification. These are useful interview evidence even after infrastructure destruction.
