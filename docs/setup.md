# Setup runbook — execute one step at a time

## 1. Accounts, tools, and repository

You already have GitHub, Azure, Azure DevOps and SonarQube Cloud accounts. Use a **private Azure DevOps project** (even when GitHub is public). Hosted pipeline free capacity and SonarQube Cloud free-plan eligibility must be confirmed before continuing; do not purchase capacity.

On macOS, install Git and (for bootstrap and viewing only) Azure CLI, kubectl, kubelogin using Homebrew. See https://brew.sh if brew is not installed.

```bash
git --version
brew install azure-cli kubectl Azure/kubelogin/kubelogin
az version
kubectl version --client
kubelogin --version
```

No local Flask, Docker, pytest, Terraform, or Helm is needed; all run on Microsoft-hosted Ubuntu agents. Terraform is installed by a pipeline script with checksum verification; Docker, Helm, jq and Azure CLI are expected on the hosted image.

Create a GitHub repository named azure-devsecops-project with an initial README and default branch main. Public is preferred for the free SonarQube Cloud analysis and interview portfolio; never commit secrets or state. If it already exists, use it.

```bash
cd ~/Documents
git clone https://github.com/YOUR_GITHUB_USERNAME/azure-devsecops-project.git
cd azure-devsecops-project
git switch -c feature/initial-application
# Assuming you extracted the ZIP into Downloads with its top-level directory:
rsync -av ~/Downloads/azure-devsecops-project/ ./
git status
git add .
git commit -m "Add Task Manager and DevSecOps pipelines"
git push -u origin feature/initial-application
```

If the branch already exists, use git switch feature/initial-application instead of -c. Review diff before commit. If you already have files in the repository, reconcile conflicts before copying; rsync does not delete unrelated files.

Open GitHub → Pull requests → New pull request, base main, compare feature/initial-application. Review and squash merge this initial bootstrap PR so Azure Pipelines can discover the YAML on main. After configuring CI, enforce PR validation for all future changes.

### Git workflow and webhooks
Use short-lived feature/fix/hotfix branches; branch from latest main, commit, push, open PR, review, CI, squash merge, delete branch. Main is releasable; environment promotion is by digest, not a branch. Git tags can identify release commits (deployment currently triggered by main, not tags).

A GitHub App event notifies Azure Pipelines about push/PR changes. The YAML trigger determines whether a run is queued. Azure DevOps checks out the precise trigger commit (for PRs generally a PR merge ref). Full history supports Gitleaks and Sonar. Status checks flow back to GitHub.

## 2. Azure DevOps project and agent
In dev.azure.com, create project Azure-DevSecOps (Private). Organization settings → Pipelines → Parallel jobs: confirm hosted capacity or request the free grant using Microsoft's instructions.
- Install the Azure Pipelines **SonarQube Cloud** Marketplace extension in the organization (not SonarQube Server).
- Project Settings → Service connections → create connections below.
- Ensure repository integration uses the Azure Pipelines GitHub App, with access only to this repo; follow the installation/authorization prompt.
- Project Settings → Pipelines settings: restrict job authorization scope, protect access to repositories, disallow secrets for fork builds and require comment approval for outside contributions if available. Do not grant privileged access to fork pipelines.

## 3. Azure identities and service connections

Two distinct service connections use workload identity federation (WIF), no client secrets:
- sc-azure-infra: Azure Resource Manager, subscription scope. This identity needs Contributor and permission to create role assignments (Role Based Access Control Administrator, or User Access Administrator). It is privileged because it creates/deletes resource groups and delegates access; use a dedicated lab subscription or restrict it appropriately. Subscription-scoped rights are a lab convenience; enterprise practice uses scope-specific/custom roles and a separate bootstrap identity.
- sc-azure-deploy: Azure Resource Manager, WIF, distinct service principal. It should NOT have subscription Contributor. Terraform grants ACR Reader/AcrPush, AKS Cluster User, and Dev/Stage namespace AKS RBAC Admin only. Use the manual WIF service connection creation flow (existing app registration, create federated credential from issuer/subject displayed in Azure DevOps). It may require temporary read access for verification; grant subscription Reader only if needed to select/verify the subscription; remove unnecessary broad privileges. Do not grant cluster admin to this identity.

For identity setup reference:
https://learn.microsoft.com/azure/devops/pipelines/release/configure-workload-identity
https://learn.microsoft.com/azure/aks/manage-azure-rbac

In Azure DevOps, restrict each service connection to its intended pipeline. Do not select “Grant access permission to all pipelines.” Add **Approvals and checks → Branch control** on each privileged service connection, allowed branch refs/heads/main, require branch protection when supported. Add similar check to Sonar service connection. Protect the source branch with required CI and PR review where practical. A YAML condition alone is not a security boundary because PR authors can edit YAML. Do not enable fork access to protected resources.

On your Mac:
```bash
az login
az account list -o table
az account set --subscription YOUR_SUBSCRIPTION_ID
az account show --query '{name:name,id:id,tenant:tenantId}' -o table

# For each service connection, copy its Application/client ID from Azure DevOps.
az ad sp show --id INFRA_CLIENT_ID --query id -o tsv
az ad sp show --id DEPLOY_CLIENT_ID --query id -o tsv
az ad signed-in-user show --query id -o tsv
```

The returned IDs are the service principal/user **object IDs**, not application IDs. Save them for the variable group and state bootstrap. If you lack rights to create apps, roles or provider registrations, ask your subscription administrator; do not substitute a password.

Verify supported regional node SKUs and quotas before Apply:
```bash
az vm list-skus -l canadacentral --size Standard_D4as_v5 --all -o table
az vm list-usage -l canadacentral -o table
az aks get-versions -l canadacentral -o table
```
A supported non-B-series system pool SKU should have at least 4 vCPUs/4 GB and support 30 pods. The lab requests one Standard_D4as_v5 node, but Azure docs also state a two-node minimum for system pools; if the API rejects one (or the SKU is unavailable), change NODE_COUNT to 2 or select another supported size. Re-estimate costs first. AKS provider picks the default supported Kubernetes version; no production SLA.

## 4. SonarQube Cloud

In SonarQube Cloud, import your GitHub repo into an organization, using free eligibility if available. The project's bound repository and default branch should match GitHub. Record the organization key and project key from the project settings or URL (not display names). Turn off automatic analysis under Administration/Analysis Method; CI-based analysis is needed for coverage. Generate a scoped analysis token (or narrowest supported token). Add Azure DevOps service connection of type SonarQube Cloud named sc-sonarqube-cloud. Paste token in secure connection settings; do not use a repo variable or commit it. Allow the application pipeline only and enforce main branch check.

### Quality profile vs. quality gate
- Profile: language-specific analysis rules. It determines what issues the scanner detects.
- Gate: pass/fail thresholds applied to the analysis result.
- New Code: focus on changes rather than legacy debt. Set the New Code definition in project administration where allowed (e.g. previous version or a reference branch, depending on plan).

If your plan allows customization, open organization **Quality Profiles** → Python → copy/extend Sonar way, name it Lab Python, activate a relevant rule (e.g. dynamic code execution) and inspect its severity. Associate this profile with the project. Keep standard baseline rules active unless there is an approved reason. For JavaScript, inspect the default profile as well.
Open **Quality Gates** → create/copy a gate named DevSecOps Quality Gate → add new-code thresholds:
- Coverage at least 80%
- Duplication no more than 3%
- Security hotspots reviewed 100%
- Reliability, security, maintainability rating A, or corresponding no-new-blocking-issues conditions in your analysis mode.
Associate the gate with the project. Review actual metric names/thresholds and Sonar's small-change coverage/duplication exclusions. If the free plan only offers built-ins, select/use Sonar way and do not pay solely for this lab. Independent pytest coverage minimum of 80% remains enforced on *all* measured app code.

The application pipeline executes SonarCloudPrepare/Analyze/Publish @4 on protected main only. Full history and coverage XML are supplied. sonar.qualitygate.wait=true forces analysis failure if the gate fails; publication is informational. PRs use test and Semgrep checks without Sonar tokens. If your licensed plan supports PR analysis and your security policy permits it, integrate PR analysis separately with protected fork settings. Do not blindly share analysis tokens with PR YAML.

For demonstration: create a short-lived branch, lower coverage by adding otherwise harmless untested logic, or introduce a synthetic eval rule violation without ever deploying it; CI must block unsafe changes. Fix/revert, then rerun. Do not introduce actual secrets or deploy vulnerable sample code.

Reference: https://docs.sonarsource.com/sonarqube-cloud/advanced-setup/ci-based-analysis/azure-pipelines/adding-analysis-to-build-pipeline/js-ts-go-python-php/

## 5. Azure Pipelines variable group

Pipelines → Library → + Variable group, name **devsecops-config**, nonsecret values only. Replace values specific to your tenant and accounts.

| Name | Value |
|---|---|
| STATE_ACCOUNT | Globally unique lowercase 3–24 character storage account name |
| ACR_NAME | Globally unique lowercase alphanumeric ACR name, 5–50 chars |
| INFRA_OBJECT_ID | infra service principal object ID |
| DEPLOY_OBJECT_ID | deploy service principal object ID |
| OPERATOR_OBJECT_ID | your Entra user object ID |
| NODE_COUNT | 1 (2 if required) |
| NODE_VM_SIZE | Standard_D4as_v5 (or confirmed supported SKU) |
| SONAR_ORG | Sonar organization key |
| SONAR_PROJECT_KEY | Sonar project key |
| DEPLOY_ENABLED | false |

Authorize only the two pipelines; restrict variable group editing and queue-time overrides. No secret belongs in this group (it is referenced by the PR validation stage). Maintain infra and deploy connections separately.

## 6. Create pipelines and environments before running

Azure DevOps → Pipelines → New pipeline → GitHub → repo → Existing Azure Pipelines YAML file → main → /azure-pipelines.yml; save as TaskManager-CI-CD. Repeat for /pipelines/infrastructure.yml, save as TaskManager-Infrastructure. Authorize their service connections and variable group as prompted. Configure main-only branch checks before running. Keep DEPLOY_ENABLED=false for now.

Pipelines → Environments:
- infra-change: None resource type, add Approvals and checks → Approvals (review plan; allow self-approval for a solo lab only), branch control main, exclusive lock.
- dev: None, automatic, main branch control, exclusive lock.
- stage: None, manual approval (yourself for solo lab; allow self-approval if needed), main branch control, exclusive lock.

Approvals live outside YAML. They cannot be implemented merely by placing an approval comment in YAML. Configure them here. Pipeline environments are deployment history records, not Kubernetes namespaces; namespaces are created by infrastructure pipeline.

On GitHub Settings → Branches/Rulesets protect main and require PR, successful Azure CI status check, and one independent review if a reviewer exists. For a solo lab, enforcing required external review could lock you out; keep PR and check requirements, describe review as an enterprise control. Run pipeline once so the check name appears. Use squash merges; don't enable bypass for untrusted users.

## 7. Run CI first (no application cloud resources)

Run application pipeline on main with DEPLOY_ENABLED=false. CI tests and scans, Quality enforces Sonar gate, Package publishes the source bundle. Image/Dev/Stage will be skipped. PRs run CI only, without deployment credentials. A failed scan must be investigated, not bypassed. Review ci-evidence, app-package and Sonar dashboard. GitHub status shows CI results.

## 8. Bootstrap Terraform remote state

This is the first Azure resource creation; minimal storage costs may begin. Run once from repository root:
```bash
export STATE_ACCOUNT="YOUR_UNIQUE_STATE_ACCOUNT"
export INFRA_OBJECT_ID="YOUR_INFRA_OBJECT_ID"
bash scripts/bootstrap-state.sh
```
The script registers required providers, creates separate rg-devsecops-state-cac (Canada Central), encrypted Standard_LRS storage with public blob access disabled, Entra-only auth, blob state container and versioning/soft delete. The authenticated operator needs subscription permission to assign roles. It grants Storage Blob Data Contributor to operator and infra identity. If Azure RBAC propagation takes longer, retry the container creation when access becomes effective. State is sensitive: never download into GitHub, publish or share it. Blob leases lock state. Storage is intentionally retained between runs. For enterprise use private endpoints with a suitable private agent and state lifecycle controls.

Infrastructure pipeline → Run pipeline → main → parameter action=plan (no provisioning). Inspect planned changes and iac-scan report. Then run action=apply. Review exact plan from terraform-plan artifact and approve infra-change only if resources, location and cost match expectations. Saved binary plan may contain sensitive data: private project, trusted users, short retention. It is not public GitHub content. Apply consumes the exact saved plan and provider lock, not a re-generated plan. If it is stale or fails, investigate and replan. Don't run both apply and destroy concurrently.

At end of Apply, the infrastructure pipeline creates restricted Dev and Stage namespaces. It uses Entra admin privileges for namespace bootstrap only. Verify AKS and registry:
```bash
az aks show -g rg-devsecops-cac -n aks-devsecops-cac --query '{state:provisioningState,sku:sku.tier}' -o table
az acr show -n YOUR_ACR_NAME --query '{sku:sku.name,loginServer:loginServer}' -o table
```

## 9. Deploy and view

Enable DEPLOY_ENABLED=true in variable group only after successful infra Apply and authorization propagation. Queue application pipeline on main (future main merges deploy while enabled). Image stage builds from package artifact, scans before pushing, records repository/digest/version/commit in release.json, and publishes image security evidence including SBOM. Dev deploys the same digest through Helm; CI agent smoke tests API and UI and runs OWASP ZAP baseline over port-forward. Stage environment approval waits after Dev succeeds. Review Dev deployment and DAST artifact before approving. Stage repeats validation using exactly the same release.json and packaged Helm chart.

On your Mac:
```bash
az login
az account set --subscription YOUR_SUBSCRIPTION_ID
bash scripts/view-app.sh dev
# Open http://localhost:8080, look for dev and build version.
# Ctrl+C and repeat:
bash scripts/view-app.sh stage
```
There is deliberately no public application URL; authenticated port-forward connects to the private ClusterIP service. No public ingress or TLS cert costs. ZAP baseline is passive analysis with spider discovery; explicit failure rules cover selected headers and suspicious comments, warnings are retained for manual review. It is not exhaustive active testing. Smoke tests explicitly cover REST routes. Only scan your own nonproduction deployments.

## 10. Stop or destroy immediately after demonstration

Save important pipeline evidence (CI test results/coverage, Sonar gate, Semgrep/Gitleaks/Trivy reports, SBOM, release.json, DAST HTML, Helm revision and screenshots) outside the deployment resources. Private pipeline retention is finite.

1. Set DEPLOY_ENABLED=false and wait for all application runs to finish/cancel queued deployments. Ensure no other infra changes are running.
2. If using the lab again soon: run `bash scripts/stop-aks.sh`. Retained disks, registry and outbound resources can still bill. Restart with `az aks start -g rg-devsecops-cac -n aks-devsecops-cac`.
3. For least cost: infrastructure pipeline → main → action=destroy. Review the saved destroy plan; approve infra-change. Terraform removes AKS, role assignments, ACR (including images), VNet, NSG and lab RG; AKS manages its node RG cleanup. State RG remains.
4. Run `bash scripts/check-cleanup.sh`; confirm both app and AKS-managed node RG are gone and no orphaned disks/IPs or other resources remain. Inspect Azure Cost Management after billing lag. Set a budget alert (alerts do not automatically stop billing).
5. When project fully retired, separately delete state storage/RG only once the destroy succeeded, no other state uses that account, and you no longer need backups. Deleting backend first loses Terraform state. Don't delete resource groups by hand during normal operation.

Recreate with action=apply and then run app pipeline. Destroying ACR loses old digests; previous release cannot be pulled unless the image is restored. Build a new release after recreation. The same digest principle applies within an active registry/release lifecycle.

## Official reference links

- AKS system pools: https://learn.microsoft.com/azure/aks/use-system-pools
- AKS pricing tiers: https://learn.microsoft.com/azure/aks/free-standard-pricing-tiers
- Azure pipelines security: https://learn.microsoft.com/azure/devops/pipelines/security/repos
- Azure approvals and checks: https://learn.microsoft.com/azure/devops/pipelines/process/approvals
- Terraform azurerm backend: https://developer.hashicorp.com/terraform/language/backend/azurerm
- Azure cost calculator: https://azure.microsoft.com/pricing/calculator/
