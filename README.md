# AWS EKS Infrastructure

![AWS](https://img.shields.io/badge/AWS-232F3E?style=for-the-badge&logo=amazonaws&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white)
![Helm](https://img.shields.io/badge/Helm-0F1689?style=for-the-badge&logo=helm&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white)

A production-style Kubernetes environment on AWS, provisioned using modular Terraform, with private worker nodes, automated DNS and TLS certificate issuance, persistent storage and infrastructure lifecycle automation.

## Project at a Glance

![Project at a Glance](<docs/AWS EKS Project at a Glance.png>)

The three Terraform configurations use separate state files and follow a defined deployment order: bootstrap, infrastructure, then platform.

## Why I Built This

The objective was to build a reusable Kubernetes infrastructure foundation on AWS, going beyond simply provisioning an EKS cluster.

I wanted to address the infrastructure and operational requirements involved in running containerised applications:

- Secure networking and workload identity.
- Automated application exposure, DNS and TLS.
- Persistent storage and workload recovery.
- Repeatable infrastructure provisioning.
- Controlled resource destruction and cost management.

## Architecture

![AWS EKS Infrastructure Architecture](<docs/AWS EKS Infrastructure Architecture.png>)

The VPC spans two Availability Zones, with two private EC2 worker nodes and an internet-facing Network Load Balancer (NLB) using IP targets to forward TCP traffic on ports 80 and 443 directly to F5 NGINX Ingress Controller pods.

NGINX terminates TLS and routes requests according to Kubernetes Ingress rules and Service backends. The Amazon EKS control plane runs in an AWS-managed VPC.

ExternalDNS manages Route 53 application records, while cert-manager obtains publicly trusted certificates from Let's Encrypt using DNS-01 validation. A single NAT Gateway provides outbound internet access for both private subnets.

## Key Features

- Modular Terraform with separate bootstrap, infrastructure and platform state files.
- Multi-AZ VPC with public and private subnets.
- Managed EKS node group configured with two private EC2 worker nodes.
- Four Helm-managed platform controllers and five managed EKS add-ons.
- Automated application DNS and TLS certificate issuance.
- EKS Pod Identity for AWS-integrated controllers.
- Dynamic encrypted gp3 EBS volume provisioning.
- Application health probes and automatic Deployment pod replacement.
- Bash-driven deployment and controlled teardown with interactive approval.

## Engineering Decisions & Trade-offs

| Decision | Why | Trade-off |
|---|---|---|
| Amazon EKS | Managed Kubernetes control plane | Additional control plane costs |
| Private worker nodes | Reduce direct internet exposure | Requires outbound connectivity to external services |
| Single NAT Gateway | Reduce infrastructure costs | Single-AZ dependency for outbound traffic |
| NLB + NGINX Ingress | Separate Layer 4 load balancing from application routing | Additional controller management |
| EKS Pod Identity | Avoid static AWS credentials in integrated workloads | EKS-specific integration |
| Separate Terraform states | Isolate state and resource ownership | Deployment ordering required |
| EBS CSI | Native persistent block storage | Volumes are AZ-specific |
| DNS-01 validation | Automate publicly trusted TLS certificate issuance | Requires DNS management permissions |

## Security

- Private worker nodes without public IP addresses.
- Restricted public EKS API access and enabled private endpoint access.
- Dedicated IAM roles using EKS Pod Identity.
- Route 53 record-management permissions scoped to the dedicated hosted zone.
- Encrypted EBS volumes and IMDSv2 enforcement on worker nodes.
- Non-root application containers with dropped Linux capabilities.
- Application CPU and memory requests and limits, readiness and liveness probes.
- Encrypted, versioned S3 remote state with native S3 state locking for infrastructure and platform; bootstrap state is local.
- Terraform state, local configuration and secret files excluded from Git through ignore rules.

## Challenges & Troubleshooting

### Helm Controller Dependencies

During deployment, cert-manager installation failed because the AWS Load Balancer Controller admission webhook had no ready endpoints.

I introduced explicit Terraform dependencies to improve controller deployment ordering and successfully installed cert-manager after the webhook became available.

### DNS Record Management

ExternalDNS created unnecessary AAAA records for an IPv4 Network Load Balancer.

I restricted managed record types to A records, removed the existing AAAA record and its associated TXT ownership record, and verified that they were not recreated during subsequent checks.

### Persistent Storage

I provisioned an encrypted gp3 EBS volume through a PVC, wrote test data, deleted the consuming Pod and manually recreated it. The replacement Pod accessed the same volume and original data.

I also verified that deleting the PVC removed the dynamically provisioned EBS volume under the Delete reclaim policy.

### Infrastructure Teardown

Versioned S3 object deletion returned an empty successful response that the destruction script treated as a failure.

I completed the remaining bootstrap destruction manually, independently verified resource removal and updated the script's response handling. The revised script has not yet been tested through another complete live teardown.

## Deployment Evidence

The original AWS deployment and separate Kubernetes storage exercise were successfully validated.

| Validation | Result |
|---|---|
| EKS worker nodes | 2 Ready |
| Kubernetes pods | 24 Ready |
| Pod restarts at final validation | 0 |
| Kubernetes deployments | 9 Available |
| Helm releases | 4 Deployed |
| Automated DNS | Passed |
| Staging and production TLS issuance | Passed |
| HTTP-to-HTTPS redirection | HTTP 301 |
| Public HTTPS connectivity with certificate verification | HTTP 200 |
| Automatic Deployment pod replacement | Passed |
| Persistent data after manual Pod recreation | Passed |
| EBS deletion following PVC removal | Passed |
| Independent AWS teardown audit | 16/16 Passed |

The results are historical observations from the original environment, not live monitoring or evidence of automatic certificate renewal or AZ failover.

## Repository Structure

```text
aws-eks-infrastructure/
├── bootstrap/       # State bucket and DNS foundation
├── terraform/       # VPC, EKS and IAM modules
├── platform/        # Helm controllers and Pod Identity
├── kubernetes/      # Application and storage manifests
├── scripts/         # Deployment and teardown automation
├── docs/            # Architecture and documentation
└── README.md
```

## Deployment

### Prerequisites

- AWS CLI configured with an authenticated AWS identity and sufficient deployment permissions.
- Terraform (tested with 1.16.1), kubectl, Helm, Bash, jq, curl and envsubst.
- An existing public Route 53 parent hosted zone for a domain you control.

```bash
git clone https://github.com/CloudRizz/aws-eks-infrastructure.git
cd aws-eks-infrastructure
```

Create and configure the local configuration files:

```bash
cp bootstrap/terraform.tfvars.example bootstrap/terraform.tfvars
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
cp kubernetes/secret.yaml.example kubernetes/secret.yaml
```

Set your domain, AWS region, permitted API CIDRs and application secret values. Keep the project name, environment, AWS region and domain configuration consistent across the Terraform layers. Review the destruction script's scope checks before using a different project name or domain.

### Provision Infrastructure

```bash
bash scripts/bootstrap.sh
bash scripts/deploy.sh
```

Review the Terraform plans before confirming each deployment.

Persistent storage testing is performed separately using the supplied StorageClass, PVC and storage demonstration Pod manifests.

### Verify Deployment

```bash
source scripts/load-env.sh

kubectl get nodes
kubectl get pods -A
kubectl get ingress -n demo
kubectl get certificates -n demo
helm list -A
curl -I "https://nginx.${DOMAIN_NAME}"
```

### Destroy Infrastructure

```bash
bash scripts/destroy.sh
```

The destruction workflow is designed to require explicit confirmation, back up Terraform state and remove resources in dependency order. Independently verify AWS resource removal after teardown.

The infrastructure is designed to be disposable to avoid unnecessary AWS charges.

## Lessons Learned

- Kubernetes infrastructure requires careful coordination between networking, IAM, storage and platform controllers.
- Terraform dependency ordering matters when deploying controllers with admission webhooks.
- Persistent storage has different lifecycle requirements from stateless workloads.
- Infrastructure destruction requires the same engineering consideration as deployment.
- Cost optimisation introduces architectural trade-offs that must be understood and documented.

## Future Improvements

- GitOps-based application delivery using Argo CD.
- Prometheus and Grafana observability.
- Automated node scaling.
- A NAT Gateway per Availability Zone for production environments.
- Pod topology spread constraints.
- Automated infrastructure security and validation pipelines.

## Project Status

The original infrastructure was successfully deployed, validated and decommissioned, with all 16 scoped AWS teardown checks passing.

The public repository includes subsequent configuration portability and script improvements that have not yet been redeployed end to end. Automatic certificate renewal and cross-AZ failover remain untested.

## Author

**Rizwan Hussain — Cloud & DevOps Engineer**

AWS Solutions Architect Associate | Terraform Associate

[GitHub — CloudRizz](https://github.com/CloudRizz)
