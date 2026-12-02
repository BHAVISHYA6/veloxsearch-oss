# VeloxSearch compared with Amazon OpenSearch Service and Elastic Cloud Enterprise

*[Leia em português](COMPARISON.pt-BR.md)*

Three ways to give teams search and log clusters without hand-building each one:

- **VeloxSearch** — open source (AGPL-3.0). Runs inside your own Kubernetes and
  manages **OpenSearch** deployments through the OpenSearch operator.
- **Amazon OpenSearch Service** — AWS's managed **OpenSearch**, in AWS Regions.
- **Elastic Cloud Enterprise (ECE)** — Elastic's self-managed orchestrator for
  **Elasticsearch and the Elastic Stack**, on your own hosts or VMs.

> **How this was written.** From each vendor's public documentation as of
> **2026-12-02** (sources at the end), and from this repository's code for
> VeloxSearch. Vendors change fast; if a row is wrong or stale, open a PR —
> corrections are welcome, including ones that make VeloxSearch look worse.
> "Not documented" means we could not find it in the official docs, not that it
> does not exist.

## At a glance

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| **Engine managed** | OpenSearch + Dashboards | OpenSearch (and legacy Elasticsearch OSS ≤ 7.10) | Elasticsearch, Kibana and the Elastic Stack (8.0+ since ECE 4.0) |
| **Where it runs** | Any conformant Kubernetes ≥ 1.30 (k3s, k0s, kubeadm, minikube) on your hardware or any cloud | AWS Regions only (34 commercial, São Paulo included) | Your hosts or VMs, on Docker or Podman — not on Kubernetes (Elastic points Kubernetes users to ECK) |
| **Licence** | AGPL-3.0, source open | Proprietary managed service | Commercial; requires an Enterprise subscription (30-day trial) |
| **Price** | Free. Paid installation and support optional (VettorData) | Per instance-hour + storage + data transfer, in USD; free tier of 750 h/month on a small instance | Not published — contact sales |
| **Smallest footprint** | 8 GiB RAM + 2 vCPU free on an existing cluster, or three servers with 4 GiB each through `install.sh` | Nothing to run yourself | "Small" baseline: 3 hosts × 128 GB RAM, described as for development, test and small-scale use |
| **Where your data lives** | Your infrastructure, in your country; no exchange-rate exposure | The AWS Region you choose; billed in USD | Your infrastructure |

## Feature by feature

**Yes** = documented and available, **Partial** = with the limits stated, **No** =
not available.

### Install and platform

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Install | One `kubectl apply`; or `install.sh` turns bare servers into a k3s HA cluster with Longhorn and VeloxSearch | Console, CLI, SDKs, CloudFormation, Terraform | Install script or Ansible playbook on every host |
| Prerequisite checks | **Yes** — numbered requirements (R1–R9) probed before anything is installed; a clear refusal naming what failed | Not applicable (managed) | Host prerequisites documented (XFS with quotas on allocators, Docker/Podman versions) |
| Installs its own dependencies | **Yes** — cert-manager, the OpenSearch operator and, when the cluster has no default storage, Longhorn; then drops its own cluster-admin | Not applicable | Not applicable |
| Air-gapped | **Partial** — the console image can be side-loaded; the bootstrap still pulls the operator, cert-manager and OpenSearch images from public registries | Not applicable | **Yes**, with or without a private registry (a local Elastic Package Registry for Agent/APM) |
| CPU architecture | amd64 (arm64 on the roadmap) | x86 and Graviton instances | x86 and ARM (since 3.5.1) |
| Control-plane availability | One replica; the managed clusters keep serving if the console is down | Managed by AWS | 3+ hosts with ZooKeeper directors |

### Creating a cluster

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| How | A four-step wizard: purpose → size → backup → review | Domain wizard or API | Deployment templates in the Cloud UI or API |
| Purpose-aware defaults | **Yes** — Observability, Security or Search set retention, index templates and (for Security) detectors | No | **Yes** — Observability, Security and cross-cluster-search templates |
| Versions offered | The three newest upstream OpenSearch 3.x releases, or any by name | Up to OpenSearch 3.9; older ones pay Extended Support | Elastic Stack 8.0 and later |
| Topology | Three nodes, every role on each; memory 1–62 GiB per node; disk grows | Dedicated manager and coordinator nodes; up to 1,002 data nodes | Instance configurations per tier, placed by allocator tags |
| Availability zones | **No** zone placement | **Yes** — 2 or 3 AZs; Multi-AZ with Standby (99.99 %) | **Yes** — 2 or 3 zones |
| Storage | The cluster's volumes: Longhorn when present (replicated), otherwise the default StorageClass; Longhorn installed when there is none | EBS, plus UltraWarm and cold storage on S3 | Local disks on allocator hosts |

### Day-2 operations

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Version upgrades | **Yes** — one node at a time, only from green, refusing downgrades and skipped majors; images checked before anything changes | **Yes** — in place (blue/green, no rollback) or clone-based with rollback | **Yes** — "a single click" |
| Configuration changes | Memory, disk growth and extra `opensearch.yml` keys, rolled node by node | Blue/green for most changes, with a dry run | Plan changes in the UI or API |
| Restart | **Yes** — rolling, from the console | **Yes** — reboot a node, restart OpenSearch or Dashboards | **Yes** — UI or API, rolling |
| Stop / pause | **No** (designed as "hibernation", not built) | Not documented | Pause an instance, stop routing, allocator maintenance mode |
| Autoscaling | **No** | Auto-Tune adjusts settings; OpenSearch Serverless scales capacity | Storage-based scale-up of data tiers; ML up and down |
| Data tiers | **No** — hot only, with ISM retention per purpose | **Yes** — UltraWarm and cold | **Yes** — hot, warm, cold, frozen (searchable snapshots) |
| "Why is it stuck?" | **Yes** — the Activity view explains a stalled operation with facts from the cluster (which shard, which node, how long) | Console notifications, EventBridge | Not documented |
| Platform upgrades | The OpenSearch operator from Settings, with an impact report first | Service software updates (required ones within 30 days) | ECE upgrades |

### Backup and restore

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Scheduled snapshots | **Yes** — to any S3-compatible store (AWS, MinIO, …), daily by default, with a "verify repository" check | **Yes** — hourly automated snapshots kept 14 days at no charge, plus manual ones to your S3 | **Yes** — every 30 minutes by default; S3, Azure, GCS (S3-compatible untested) |
| Restore from the UI | **No** — not designed yet; restore with the OpenSearch snapshot API | Through the snapshot API | **Yes** — into an existing or a new deployment, including from another deployment |

### Security

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Console sign-in | One admin account (multi-user accounts behind a flag); no SSO yet | AWS IAM | Native users, LDAP, Active Directory, SAML; four platform roles |
| Sign-in to each cluster's Dashboards | **Yes** — LDAP/Active Directory, OIDC (Keycloak, Entra ID, Okta, Google), SAML, JWT; the built-in admin stays as break-glass; reachability probed before saving | Cognito, SAML, HTTP basic; IAM Identity Center for OpenSearch UI | SSO per orchestrator or per deployment |
| Network controls | Per-deployment IP allow-list; ingress TLS with your certificate | VPC, security groups, fine-grained access control | IP filtering |
| Encryption at rest | Left to the storage layer | **Yes** | Not out of the box — encrypt the host disks |
| The platform's own privileges | Drops its cluster-admin after bootstrap; collectors write with a least-privilege account | Managed by AWS | Not applicable |
| Supply chain | cosign-signed images, digest-pinned install manifest, ed25519-signed integration packages | Managed by AWS | Not documented |

### Getting data in

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Logs from Kubernetes | **Yes** — cluster logs and events, offered in the create wizard | Bring your own shipper | Elastic Agent |
| Integrations catalogue | **Yes** — signed packages (pipeline, template, dashboards, collector config): nginx, PostgreSQL, MySQL, Redis, MongoDB, Kafka, RabbitMQ, Traefik, syslog, Docker, Kubernetes events and more | Ingestion from Kinesis, Firehose, CloudWatch Logs, S3, DynamoDB | **Yes** — 300+ Elastic integrations |
| Agents on hosts outside the cluster | **Yes** — Velox Mesh: a fleet view, policies with revisions, OpAMP; you install Fluent Bit | Not documented | **Yes** — Fleet Server |
| Traces and metrics | **Yes**, optional per deployment — OpenTelemetry Collector, Data Prepper, Cortex | OpenSearch Ingestion (Data Prepper, billed in OCUs) | APM through the Integrations Server |

### Automation and organisation

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| API | JSON API behind the console (session auth; not yet documented as a public API) | Full AWS API, CLI and SDKs | REST API and `ecctl` |
| Infrastructure as code | No Terraform provider or Helm chart yet | CloudFormation, Terraform | Terraform provider |
| Multiple teams | Self-serve accounts with per-tenant namespaces, quotas and network policy — off by default | AWS accounts and IAM; Dashboards tenants | "Multi-tenant orchestration platform"; four fixed platform roles |
| Support | Community (GitHub Discussions); paid support from VettorData | AWS Support plans; 99.9 % SLA (99.99 % with Multi-AZ Standby) | Elastic Enterprise support |

## When each one fits

**Pick VeloxSearch when** you want OpenSearch on infrastructure you control —
on-premises, a local provider, or any cloud's Kubernetes — with a guided console
instead of hand-written operator resources; when data has to stay in your
country and you do not want a bill that moves with the dollar; and when a
three-server cluster is the size you need, not three 128 GB hosts.

**Amazon OpenSearch Service is ahead** when you are already on AWS and want
nothing to operate: managed availability zones and SLA, warm and cold tiers,
blue/green changes, and the AWS ingestion services.

**Elastic Cloud Enterprise is ahead** when you are standardised on the Elastic
Stack, need data tiers, autoscaling and restore in the UI across many
deployments, have the hosts it asks for, and have an Enterprise subscription.

**Where VeloxSearch is still catching up** — stated so nobody finds out the
hard way: no restore in the UI, no data tiers, no autoscaling, no zone-aware
placement, no stop/start, a single-admin console without SSO, amd64 only, and a
console API that is not yet documented for public use. The
[roadmap](ROADMAP.md) says which of these are being worked on.

## Sources

VeloxSearch: this repository — [README](../README.md),
[REQUIREMENTS.md](REQUIREMENTS.md), [INSTALL.md](INSTALL.md),
[ROADMAP.md](ROADMAP.md), [CHANGELOG.md](../CHANGELOG.md) and the source.

Amazon OpenSearch Service (checked 2026-12-02):
[what it is](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/what-is.html) ·
[Regions](https://docs.aws.amazon.com/general/latest/gr/opensearch-service.html) ·
[pricing](https://aws.amazon.com/opensearch-service/pricing/) ·
[free tier](https://aws.amazon.com/free/analytics/) ·
[Multi-AZ](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/managedomains-multiaz.html) ·
[configuration changes](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/managedomains-configuration-changes.html) ·
[version upgrades](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/version-migration.html) ·
[service software](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/service-software.html) ·
[restart](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/restart-node.html) ·
[Auto-Tune](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/auto-tune.html) ·
[UltraWarm](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/ultrawarm.html) ·
[cold storage](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/cold-storage.html) ·
[snapshots](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/managedomains-snapshots.html) ·
[OpenSearch UI](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/application.html) ·
[Ingestion](https://docs.aws.amazon.com/opensearch-service/latest/developerguide/ingestion.html) ·
[FAQ](https://aws.amazon.com/opensearch-service/faqs/)

Elastic Cloud Enterprise (checked 2026-12-02):
[overview](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise) ·
[ECE vs ECK](https://www.elastic.co/docs/deploy-manage/deploy) ·
[software](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/ece-software-prereq) and
[hardware](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/ece-hardware-prereq) prerequisites ·
[small installation](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/deploy-small-installation) ·
[subscriptions](https://www.elastic.co/pricing/self-managed) ·
[licence in ECE](https://www.elastic.co/docs/deploy-manage/license/manage-your-license-in-ece) ·
[deployment templates](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/deployment-templates) ·
[high availability](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/ece-ha) ·
[upgrades](https://www.elastic.co/docs/deploy-manage/upgrade/deployment-or-cluster/upgrade-on-ece) ·
[autoscaling](https://www.elastic.co/docs/deploy-manage/autoscaling/autoscaling-in-ece-and-ech) ·
[restart](https://www.elastic.co/docs/deploy-manage/maintenance/start-stop-services/restart-an-ece-deployment) ·
[maintenance](https://www.elastic.co/docs/deploy-manage/maintenance/ece/deployments-maintenance) ·
[data tiers](https://www.elastic.co/docs/manage-data/lifecycle/data-tiers) ·
[snapshots](https://www.elastic.co/docs/deploy-manage/tools/snapshot-and-restore/cloud-enterprise) ·
[users and roles](https://www.elastic.co/docs/deploy-manage/users-roles/cloud-enterprise-orchestrator) ·
[traffic filtering](https://www.elastic.co/docs/deploy-manage/security/traffic-filtering) ·
[data security](https://www.elastic.co/docs/deploy-manage/security/data-security) ·
[Integrations Server](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/manage-integrations-server) ·
[integrations](https://www.elastic.co/docs/reference/integrations) ·
[air-gapped](https://www.elastic.co/docs/deploy-manage/deploy/cloud-enterprise/air-gapped-install) ·
[Terraform](https://www.elastic.co/docs/reference/cloud/cloud-enterprise/ece-api-terraform)

*Amazon OpenSearch Service, AWS, Elastic, Elasticsearch, Kibana and Elastic
Cloud Enterprise are trademarks of their respective owners, named here only to
compare. VeloxSearch is not affiliated with Amazon or Elastic.*
