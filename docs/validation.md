# Validation performed during project creation

| Check | Result |
|---|---|
| Install final Python runtime and test dependencies | Passed on Python 3.12 |
| Pytest | 8 passed |
| Python coverage | 98.61%, 71 of 72 measured statements |
| Gunicorn configuration check | Passed |
| Python syntax | Passed |
| JavaScript syntax (Node) | Passed |
| Bash script syntax (bash -n) | Passed |
| Non-templated YAML parse (PyYAML) | Passed |
| Terraform HCL syntax parse (python-hcl2) | Passed |
| Terraform fmt | Formatted and checked |
| Terraform init without backend | Passed; AzureRM 4.81.0 signed provider installed, provider lock included |
| Terraform validate | **Not completed**: execution sandbox prohibits the Unix socket needed by provider plugin. Pipeline runs validate with normal agent permissions |
| Helm 3.17.3 lint | Passed |
| Helm template render | Dev and Stage passed with a synthetic digest; no Kubernetes connection used |

No Azure resources were provisioned, no GitHub or Azure account changes were made, no pipeline was run and no credentials are embedded. Tests were executed in the assistant workspace only; there is no required local application test on your Mac.

Live Azure DevOps schema/template evaluation, SonarQube Cloud extension and quality gate/profile setup, real SAST/SCA/IaC/DAST runs, Docker image build, Azure subscription permissions, Terraform provider validation/plan/apply, AKS provisioning and actual Kubernetes deployment remain unverified until the first real pipeline execution. Cloud services, provider behavior, costs, SKU availability, licensing, scanner findings and external image availability may change.

One node is requested for cost, but AKS documentation lists a two-node system pool requirement; have NODE_COUNT=2 as fallback after confirming quota/cost. Public AKS API and ACR endpoints are intentionally authenticated lab compromises. No public app IP, database, required paid monitoring or production resources. Veracode is an optional alternative, not included as an active licensed scan.
