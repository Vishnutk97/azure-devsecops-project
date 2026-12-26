# Azure DevSecOps Task Manager

A real Flask web application deployed through Azure Pipelines to AKS in Canada Central. This is a **cost-optimized nonproduction lab**, not a highly available production deployment. Dev and Stage share an AKS cluster; data lives in memory. No database, public application load balancer, paid monitoring workspace, SonarQube VM, or agent VM is required.

## Start here (macOS)

Follow [the setup runbook](docs/setup.md) in order. It contains all account configuration, Azure permissions, GitHub and Azure Pipelines setup, SonarQube profile/gate steps, and deployment verification. Local application testing is **not required**. Nothing is provisioned by extracting this archive.

1. Extract this ZIP on your Mac, open Terminal, and copy the included files into your existing cloned GitHub repository.
2. Create/commit the feature branch; follow the Git workflow in the runbook.
3. Configure Azure DevOps and SonarQube Cloud; first run CI with `DEPLOY_ENABLED=false`.
4. Bootstrap remote state. Run the infrastructure pipeline with `action=apply`, review the plan, approve.
5. Enable deployment and queue the app pipeline on main. Approve Stage only after Dev smoke tests and DAST pass.
6. View both applications, save screenshots and evidence, then run the infrastructure pipeline with `action=destroy`. Disable deployment first.

## Architecture

```mermaid
flowchart TD
  GH[GitHub: protected main and feature PRs] -->|GitHub App events| CI[Azure Pipelines: CI]
  GH --> INF[Manual infrastructure pipeline]
  CI --> Test[Pytest and coverage]
  Test --> SAST[Semgrep / Gitleaks / Trivy SCA and IaC]
  SAST --> SQ[SonarQube Cloud quality gate on main]
  SQ --> P[Pipeline application artifact]
  P --> D[Docker build + Trivy / SBOM]
  D -->|AcrPush via federation| ACR[Azure Container Registry Basic]
  INF -->|Plan / approval / apply| AKS
  INF --> STATE[Separate Blob state storage]
  subgraph AZ[Azure Canada Central]
    ACR
    STATE
    subgraph VNET[VNet / subnet / NSG]
      subgraph AKS[AKS Free tier]
        DEV[Dev namespace: Helm / ClusterIP]
        STAGE[Stage namespace: Helm / ClusterIP]
      end
    end
  end
  ACR -->|Kubelet identity: image digest| DEV
  DEV -->|Smoke + ZAP baseline + approval| STAGE
  ACR -->|Same image digest| STAGE
  MAC[Browser via kubectl port-forward] --> DEV
  MAC --> STAGE
```

## Repository map

| Path | Responsibility |
|---|---|
| app/ | Flask backend, REST endpoints, frontend |
| tests/ | Pytest application validation |
| requirements*.txt | Runtime and test dependencies |
| Dockerfile | Non-root Gunicorn application container |
| terraform/ | Azure resource group, VNet, NSG, AKS, ACR, identities, role assignments and remote backend |
| helm/task-manager/ | Deployment, service, probes, limits, config, service account and network policy |
| azure-pipelines.yml | CI, Quality, Package, Image, Dev, Stage |
| pipelines/infrastructure.yml | Manual plan/apply/destroy |
| pipelines/templates/deploy.yml | Reusable Dev/Stage deployment stage |
| security/ | Custom Semgrep and ZAP policy |
| scripts/ | Bootstrap, Terraform auth, scanning, deploy/testing, cleanup and viewing |
| docs/setup.md | Step-by-step setup |
| docs/architecture.md | Responsibilities, failures, alternatives and cost |
| docs/interview-guide.md | Production promotion, interview scenarios |
| docs/troubleshooting.md | Diagnostics and common errors |
| docs/validation.md | What was checked and what remains unverified |

The project uses immutable image references for environment promotion. Image base tags, scanner versions/databases, dependency releases, and Terraform providers may change or reveal vulnerabilities. Do not bypass gates to make a pipeline green; update versions or document a narrowly scoped, approved exception.

## Security boundaries

Azure API access is Entra authenticated. AKS and ACR public **control/data endpoints** are intentionally used for hosted agent reachability; the application itself is not exposed publicly. Do not expose this unauthenticated demonstration app on the internet. The Azure DevOps project must be private; GitHub may be public. External protected-resource checks must be configured as described in the runbook. Do not grant privileged credentials to untrusted pull requests.

This archive is initial source code, not evidence of a successful live deployment. No cloud API calls or deployments were performed during creation.
