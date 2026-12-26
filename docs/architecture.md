# Architecture and engineering trade-offs

## Request flow

Browser → authenticated kubectl port-forward / Kubernetes API → ClusterIP Service → Pod (Gunicorn on port 8080) → Flask route → thread-safe in-process task dictionary. Responses are JSON or rendered HTML. JavaScript updates the DOM with textContent (not HTML injection). Kubernetes probes use /health and /ready. ConfigMap sets environment and build version. A single Gunicorn worker is intentional so all threads share the demo data. Restarting, rolling updates or scaling replicas loses or splits data; production needs durable external data and a real authentication model.

## Resource responsibilities

| Component | Purpose and integration | Failure / limitation / alternative |
|---|---|---|
| GitHub | Source of truth; GitHub App events queue Azure Pipelines, statuses return to PR | No webhook means no trigger; use manual run to isolate. Azure Repos alternative |
| Azure Pipelines | Orchestrates isolated hosted jobs, publishes test reports/artifacts and deployments | Free job quota and timeout limits; self-hosted agents cost and need patching |
| SonarQube Cloud | Scanner and cloud analysis; quality profile controls rules, gate controls pass/fail | SaaS outage or gate fail blocks package, plan limits customization; self-managed SonarQube costs VM/DB |
| Semgrep | Static source rules; findings fail CI | Pattern coverage and false positives; Veracode commercial policy scanning alternative |
| Gitleaks | Scans Git history for secrets; redacted JSON | False positives possible; rotate real secrets, don't merely remove from latest commit |
| Trivy | SCA, image vulnerabilities, IaC misconfigurations, CycloneDX SBOM | DB download errors or high/critical fixable findings block; unfixed risks retained via policy choices below |
| ZAP | DAST against deployed target via local port-forward | Passive baseline cannot prove auth/business logic or all API flows; controlled active/API scan in nonproduction can extend coverage |
| Pipeline artifacts | Application archive and chart, evidence, immutable release metadata | Retention finite; private plan files may contain sensitive material |
| Terraform | Declarative resource graph, plan and apply/destroy | State lock/permission/provider/quota failures; IaC alternatives Bicep/ARM/Pulumi |
| State Blob | Separate persistent encrypted state, lease lock, versioning | Retained small cost, loss impedes destroy; local state unsuitable for shared agents |
| Resource group | Lifecycle container for resources | Avoid manual deletion; Terraform destroy graph knows dependencies |
| VNet/subnet | Node address space (10.10.0.0/16, node subnet 10.10.1.0/24); Azure CNI Overlay uses separate pod CIDR | Overlap with private networks disrupts routes; overlay conserves VNet IPs |
| NSG | Default deny Internet inbound and allow required virtual network/SLB traffic; no arbitrary app ports | NSG is subnet L3/L4, not pod-level security; Azure Firewall/NAT improve enterprise egress but cost money |
| Managed identity | AKS control plane manipulates network via scoped RBAC; kubelet AcrPull | Missing role assignment causes cluster creation/pull failure. WIF for pipeline is separate |
| ACR Basic | Registry stores scanned images; admin account disabled; ACR Azure RBAC | Registry retention/deletion impacts rollback; public endpoint authenticated; Premium for private access where needed |
| AKS Free | Managed Kubernetes API; one economical non-B-series system node where supported; system and apps share node | Single node is not highly available; system pool SKU and minimum nodes vary; production requires user pool, multi-zone nodes and SLA |
| Standard outbound LB/IP | Azure-managed outbound connectivity (pulls and platform traffic); not an app load balancer | Some costs continue when stopped; no NAT provided |
| Helm | Reusable chart and per-environment values; atomic upgrade rollback on rollout failure | Does not rollback successful deployments later found vulnerable by ZAP automatically; investigate and manually roll back |
| NetworkPolicy | Cilium policy restricts app ingress to namespace peers and denies outbound | Not full namespace isolation; port-forward via kube API bypasses normal Service traffic and is authorized by RBAC |
| Key Vault | Optional for actual application credentials; not required by this app | Not provisioned to reduce costs; use AKS workload identity with Key Vault access in prod |
| Monitoring | kubectl logs/events/status, Helm history, pipeline evidence | No paid Azure Monitor workspace. Long term metrics, reliability dashboards and alerts require additional tooling |

## Security enforcement

| Gate | Behavior |
|---|---|
| Unit tests | Failure or total code coverage below 80% fails CI |
| SonarQube Cloud | Main analysis with qualitygate.wait; profile/gate configured in cloud; free-plan constraints |
| Semgrep | Registry p/python plus local rules; any reported finding under selected rules causes scan failure |
| Gitleaks | Git history scan; secrets redacted; nonzero fails |
| SCA and image | Trivy blocks HIGH/CRITICAL fixable findings; --ignore-unfixed intentionally does not block unfixed findings. Re-run without this option to inspect them; never claim no vulnerabilities |
| IaC | Full JSON retained; critical severity blocks; high severity must be reviewed before manual Apply/Stage approval |
| DAST | Selected passive ZAP rules FAIL, other warnings reported; scanner execution errors fail |
| Approval | External Azure DevOps environment checks gate Stage and infrastructure mutations |

Tool versions are example release pins; image tags are not immutable. Validate trusted scanner images, review current security advisories, and pin verified image digests for enterprise. Registry rule packs and vulnerability feeds evolve. Docker build uses a Python 3.12 slim tag with --pull for security updates, not reproducible bit-for-bit; production uses a vetted base-image digest and lock hashes. The promoted result is still immutable because it is referenced by digest.

## Cost

AKS Free tier removes management fee, not node/disks/LB/egress charges. Sonar Cloud and hosted agents depend on free-plan eligibility. Node SKU and quantity determine most cost. Use current Azure pricing calculator in Canada Central and your currency/subscription for a quote; no verified dollar amount is included. Two nodes approximately double node compute, not all costs. Only provision after CI is healthy. Destroy after demo; keep state storage minimally. No separate staging cluster, VM, PostgreSQL, database, NAT, Firewall, Bastion or App Gateway. A budget alert is not a spending cap.

Production separation: dedicated prod cluster/subscription, network isolation, dedicated system/user pools with multiple nodes, private connectivity and isolated agents, ingress TLS and WAF, persistence, secrets, observability, SLOs and backup/DR.
