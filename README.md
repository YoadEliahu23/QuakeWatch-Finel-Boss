# QuakeWatch — DevOps Final Project

## Overview

QuakeWatch is an earthquake monitoring web application deployed on a fully automated AWS infrastructure using Kubernetes, Terraform, CI/CD and GitOps principles.

This project was developed as part of my DevOps course, focusing on infrastructure provisioning, container orchestration, deployment automation, monitoring and security.

The original application was forked from [QuakeWatch](https://github.com/eduardbrook/QuakeWatch). My contribution focuses on the DevOps architecture, infrastructure, automation and application integrations.

## Technologies

| Category | Technologies |
|---|---|
| Cloud | AWS EC2, VPC, IAM, SSM |
| Infrastructure as Code | Terraform |
| Containerization | Docker, Docker Hub |
| Orchestration | Kubernetes, K3s, Helm |
| CI/CD | GitHub Actions |
| GitOps | Argo CD |
| Monitoring | Prometheus, Grafana |
| Database | PostgreSQL |
| Networking | Traefik, Flannel |
| Automation | Bash, Cloud-init |
| Application | Python, Flask |

## Architecture

The infrastructure consists of a two-node K3s cluster deployed across two AWS Availability Zones.

**Application Node — K3s Server**
- Kubernetes control plane
- QuakeWatch application
- Traefik ingress controller
- Public HTTP access

**Monitoring Node — K3s Agent**
- Prometheus
- Grafana
- Alertmanager
- PostgreSQL with persistent storage

Workload placement is controlled through Kubernetes node labels and node selectors.

```mermaid
flowchart TD
    Users[Internet Users] --> Traefik
    GitHub[GitHub Repository] --> CI[GitHub Actions]
    CI --> DockerHub[Docker Hub]
    Terraform --> AWS
    GitHub --> Argo

    subgraph AWS["AWS - eu-central-1"]
        SSM[AWS SSM Parameter Store]

        subgraph K3s["K3s Cluster"]
            Argo[Argo CD]

            subgraph Node1["EC2 - Application Node"]
                Server[K3s Server]
                Traefik[Traefik Ingress]
                App[QuakeWatch]
                HPA[Horizontal Pod Autoscaler]
                Traefik --> App
                HPA --> App
            end

            subgraph Node2["EC2 - Monitoring Node"]
                Agent[K3s Agent]
                Prometheus[Prometheus]
                Grafana[Grafana]
                Alertmanager[Alertmanager]
                DB[PostgreSQL]
                PVC[Persistent Storage]

                Grafana --> Prometheus
                Prometheus --> Alertmanager
                DB --> PVC
            end

            Server <--> Agent
            Argo --> App
            Argo --> DB
            Argo --> Prometheus
            App --> DB
        end

        SSM --> Server
        SSM --> Agent
    end

    DockerHub --> App
```

## Infrastructure Automation

Terraform provisions the AWS infrastructure, including the VPC, subnets, security groups, EC2 instances and IAM resources.

Cloud-init and Bash scripts automatically:

1. Install K3s and configure the cluster.
2. Store and retrieve the cluster joining token through AWS SSM Parameter Store.
3. Join the monitoring node to the cluster.
4. Install Helm and Argo CD.
5. Retrieve application credentials and create Kubernetes Secrets.
6. Bootstrap PostgreSQL, monitoring and QuakeWatch through Argo CD.

Once the prerequisites are configured, the infrastructure can be deployed without manually installing components on EC2.

## CI/CD and GitOps

GitHub Actions handles continuous integration and Docker image publishing.

- Pull requests trigger linting and Docker build validation.
- Changes merged into the main branch trigger Docker image publishing to Docker Hub.
- Argo CD manages Kubernetes deployments from Git.
- Automated synchronization and self-healing maintain the desired configuration.

## Kubernetes Features

- Helm-based application deployment
- Three application replicas
- Horizontal Pod Autoscaling
- Liveness and readiness probes
- CPU and memory resource management
- ConfigMaps and Secrets
- Persistent Volume Claims
- Scheduled health-check CronJob
- Workload placement using node selectors

## Monitoring and Database

Prometheus collects Kubernetes and infrastructure metrics, while Grafana provides monitoring dashboards.

PostgreSQL stores application request information, including:

- Hashed visitor IP addresses using HMAC-SHA256
- Request endpoints
- HTTP methods
- Request timestamps

## Security

- AWS SSM Session Manager for instance administration
- AWS SSM SecureString parameters for sensitive credentials
- Kubernetes Secrets generated during infrastructure bootstrap
- Restricted inter-node communication through security groups
- No public database or monitoring service access
- Sensitive Terraform files excluded from version control

## Deployment

### Prerequisites

- Terraform
- AWS CLI and appropriate IAM permissions
- AWS Session Manager plugin
- SSH public key for EC2 provisioning
- Required SecureString parameters configured in AWS SSM Parameter Store

### Provision the infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

The bootstrap scripts automatically configure the Kubernetes cluster and initialize Argo CD, which manages the application deployments.

### Verify the deployment

```bash
kubectl get nodes
kubectl get pods -A
kubectl get applications -n argocd
```

### Destroy the infrastructure

```bash
terraform destroy
```

Destroying the infrastructure may permanently delete locally persisted database and monitoring data.

## Future Improvements

- HTTPS and TLS certificates
- Dedicated least-privilege IAM roles
- Immutable Docker image versioning
- Remote Terraform state management
- Automated database backups
- High-availability Kubernetes control plane

## Author

**Yoad Eliahu**

DevOps Final Project

[GitHub](https://github.com/YoadEliahu23)
