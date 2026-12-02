# VeloxSearch comparado ao Amazon OpenSearch Service e ao Elastic Cloud Enterprise

*[Read in English](COMPARISON.md)*

Três formas de dar às equipes clusters de busca e de logs sem montar cada um à
mão:

- **VeloxSearch** — open source (AGPL-3.0). Roda dentro do seu próprio
  Kubernetes e gerencia deployments **OpenSearch** pelo operator do OpenSearch.
- **Amazon OpenSearch Service** — o **OpenSearch** gerenciado da AWS, nas
  regiões da AWS.
- **Elastic Cloud Enterprise (ECE)** — o orquestrador self-managed da Elastic
  para **Elasticsearch e o Elastic Stack**, nos seus próprios hosts ou VMs.

> **Como isto foi escrito.** A partir da documentação pública de cada fornecedor
> em **2026-12-02** (fontes no fim) e, para o VeloxSearch, do código deste
> repositório. Os fornecedores mudam rápido; se uma linha estiver errada ou
> desatualizada, abra um PR — correções são bem-vindas, inclusive as que
> deixam o VeloxSearch pior na foto. "Não documentado" quer dizer que não
> encontramos na documentação oficial, não que não exista.

## Visão geral

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| **Motor gerenciado** | OpenSearch + Dashboards | OpenSearch (e o legado Elasticsearch OSS ≤ 7.10) | Elasticsearch, Kibana e o Elastic Stack (8.0+ desde o ECE 4.0) |
| **Onde roda** | Qualquer Kubernetes conforme ≥ 1.30 (k3s, k0s, kubeadm, minikube), no seu hardware ou em qualquer nuvem | Só em regiões da AWS (34 comerciais, São Paulo incluída) | Nos seus hosts ou VMs, com Docker ou Podman — não em Kubernetes (para Kubernetes a Elastic indica o ECK) |
| **Licença** | AGPL-3.0, código aberto | Serviço gerenciado proprietário | Comercial; exige assinatura Enterprise (trial de 30 dias) |
| **Preço** | Gratuito. Instalação e suporte pagos opcionais (VettorData) | Por hora de instância + armazenamento + tráfego, em dólar; free tier de 750 h/mês numa instância pequena | Não publicado — falar com vendas |
| **Menor instalação** | 8 GiB de RAM + 2 vCPU livres num cluster existente, ou três servidores de 4 GiB cada pelo `install.sh` | Nada para rodar por conta própria | Base "small": 3 hosts × 128 GB de RAM, descrita como para desenvolvimento, teste e uso em pequena escala |
| **Onde ficam os dados** | Na sua infraestrutura, no seu país; sem exposição ao câmbio | Na região da AWS que você escolher; cobrança em dólar | Na sua infraestrutura |

## Recurso por recurso

**Sim** = documentado e disponível, **Parcial** = com os limites indicados,
**Não** = não disponível.

### Instalação e plataforma

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Instalação | Um `kubectl apply`; ou o `install.sh` transforma servidores crus num cluster k3s HA com Longhorn e VeloxSearch | Console, CLI, SDKs, CloudFormation, Terraform | Script de instalação ou playbook Ansible em cada host |
| Verificação de pré-requisitos | **Sim** — requisitos numerados (R1–R9) verificados antes de instalar qualquer coisa; recusa clara dizendo o que falhou | Não se aplica (gerenciado) | Pré-requisitos dos hosts documentados (XFS com quotas nos allocators, versões de Docker/Podman) |
| Instala as próprias dependências | **Sim** — cert-manager, o operator do OpenSearch e, quando o cluster não tem armazenamento padrão, o Longhorn; depois abre mão do próprio cluster-admin | Não se aplica | Não se aplica |
| Sem internet (air-gapped) | **Parcial** — a imagem do console pode ser carregada localmente; o bootstrap ainda baixa as imagens do operator, do cert-manager e do OpenSearch de registries públicos | Não se aplica | **Sim**, com ou sem registry privado (um Elastic Package Registry local para Agent/APM) |
| Arquitetura de CPU | amd64 (arm64 no roadmap) | Instâncias x86 e Graviton | x86 e ARM (desde a 3.5.1) |
| Disponibilidade do control plane | Uma réplica; os clusters gerenciados continuam servindo se o console cair | Gerenciada pela AWS | 3+ hosts com directors ZooKeeper |

### Criando um cluster

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Como | Um assistente de quatro passos: propósito → tamanho → backup → revisão | Assistente de domínio ou API | Templates de deployment na Cloud UI ou API |
| Padrões por propósito | **Sim** — Observabilidade, Segurança ou Busca definem retenção, templates de índice e (em Segurança) detectores | Não | **Sim** — templates de Observability, Security e cross-cluster search |
| Versões oferecidas | As três versões mais novas do OpenSearch 3.x, ou qualquer uma pelo nome | Até o OpenSearch 3.9; as antigas pagam Extended Support | Elastic Stack 8.0 em diante |
| Topologia | Três nós, todos os papéis em cada um; memória de 1 a 62 GiB por nó; disco cresce | Nós dedicados de manager e coordinator; até 1.002 nós de dados | Configurações de instância por tier, posicionadas por tags de allocator |
| Zonas de disponibilidade | **Não** há posicionamento por zona | **Sim** — 2 ou 3 AZs; Multi-AZ com Standby (99,99 %) | **Sim** — 2 ou 3 zonas |
| Armazenamento | Os volumes do cluster: Longhorn quando presente (replicado), senão a StorageClass padrão; o Longhorn é instalado quando não há nenhuma | EBS, mais UltraWarm e cold storage no S3 | Discos locais dos hosts allocator |

### Operação no dia a dia

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Upgrade de versão | **Sim** — um nó por vez, só a partir do verde, recusando downgrades e saltos de major; imagens verificadas antes de mudar qualquer coisa | **Sim** — in place (blue/green, sem rollback) ou por clone, com rollback | **Sim** — "um clique" |
| Mudanças de configuração | Memória, aumento de disco e chaves extras do `opensearch.yml`, aplicadas nó a nó | Blue/green para a maioria das mudanças, com dry run | Mudanças de plano na UI ou API |
| Restart | **Sim** — rolling, pelo console | **Sim** — reiniciar um nó, o OpenSearch ou o Dashboards | **Sim** — UI ou API, rolling |
| Parar / pausar | **Não** (desenhado como "hibernação", não implementado) | Não documentado | Pausar instância, parar o roteamento, modo de manutenção do allocator |
| Autoscaling | **Não** | O Auto-Tune ajusta configurações; o OpenSearch Serverless escala capacidade | Aumento de tiers de dados por armazenamento; ML para cima e para baixo |
| Tiers de dados | **Não** — só hot, com retenção ISM por propósito | **Sim** — UltraWarm e cold | **Sim** — hot, warm, cold, frozen (searchable snapshots) |
| "Por que travou?" | **Sim** — a aba Atividade explica uma operação parada com fatos do cluster (qual shard, qual nó, há quanto tempo) | Notificações no console, EventBridge | Não documentado |
| Upgrade da plataforma | O operator do OpenSearch pelas Configurações, com relatório de impacto antes | Service software updates (os obrigatórios em até 30 dias) | Upgrades do ECE |

### Backup e restauração

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Snapshots agendados | **Sim** — para qualquer armazenamento compatível com S3 (AWS, MinIO, …), diário por padrão, com verificação do repositório | **Sim** — snapshots automáticos a cada hora, guardados 14 dias sem custo, mais os manuais no seu S3 | **Sim** — a cada 30 minutos por padrão; S3, Azure, GCS (compatível com S3 não testado) |
| Restauração pela interface | **Não** — ainda não desenhada; restaure pela API de snapshots do OpenSearch | Pela API de snapshots | **Sim** — num deployment existente ou novo, inclusive a partir de outro deployment |

### Segurança

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Login no console | Uma conta admin (contas múltiplas atrás de uma flag); ainda sem SSO | AWS IAM | Usuários nativos, LDAP, Active Directory, SAML; quatro papéis de plataforma |
| Login no Dashboards de cada cluster | **Sim** — LDAP/Active Directory, OIDC (Keycloak, Entra ID, Okta, Google), SAML, JWT; o admin interno fica como acesso de emergência; conectividade testada antes de salvar | Cognito, SAML, HTTP basic; IAM Identity Center para o OpenSearch UI | SSO por orquestrador ou por deployment |
| Controles de rede | Lista de IPs permitidos por deployment; TLS no ingress com o seu certificado | VPC, security groups, controle de acesso granular | Filtro de IP |
| Criptografia em repouso | Fica com a camada de armazenamento | **Sim** | Não vem pronta — criptografe os discos dos hosts |
| Privilégios da própria plataforma | Abre mão do cluster-admin após o bootstrap; coletores gravam com uma conta de privilégio mínimo | Gerenciados pela AWS | Não se aplica |
| Cadeia de suprimentos | Imagens assinadas com cosign, manifesto de instalação fixado por digest, pacotes de integração assinados com ed25519 | Gerenciada pela AWS | Não documentado |

### Coleta de dados

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| Logs do Kubernetes | **Sim** — logs e eventos do cluster, oferecidos no assistente de criação | Traga o seu coletor | Elastic Agent |
| Catálogo de integrações | **Sim** — pacotes assinados (pipeline, template, dashboards, configuração do coletor): nginx, PostgreSQL, MySQL, Redis, MongoDB, Kafka, RabbitMQ, Traefik, syslog, Docker, eventos do Kubernetes e outros | Ingestão de Kinesis, Firehose, CloudWatch Logs, S3, DynamoDB | **Sim** — mais de 300 integrações da Elastic |
| Agentes em hosts fora do cluster | **Sim** — Velox Mesh: visão de frota, policies com revisões, OpAMP; você instala o Fluent Bit | Não documentado | **Sim** — Fleet Server |
| Traces e métricas | **Sim**, opcional por deployment — OpenTelemetry Collector, Data Prepper, Cortex | OpenSearch Ingestion (Data Prepper, cobrado em OCUs) | APM pelo Integrations Server |

### Automação e organização

| | VeloxSearch | Amazon OpenSearch Service | Elastic Cloud Enterprise |
| --- | --- | --- | --- |
| API | API JSON por trás do console (autenticação por sessão; ainda não documentada como API pública) | API completa da AWS, CLI e SDKs | API REST e `ecctl` |
| Infraestrutura como código | Ainda sem provider Terraform ou Helm chart | CloudFormation, Terraform | Provider Terraform |
| Várias equipes | Contas self-service com namespace, quotas e network policy por tenant — desligado por padrão | Contas AWS e IAM; tenants no Dashboards | "Plataforma de orquestração multi-tenant"; quatro papéis fixos de plataforma |
| Suporte | Comunidade (GitHub Discussions); suporte pago da VettorData | Planos AWS Support; SLA de 99,9 % (99,99 % com Multi-AZ Standby) | Suporte Enterprise da Elastic |

## Quando cada um faz sentido

**Escolha o VeloxSearch quando** quiser OpenSearch numa infraestrutura que você
controla — on-premises, um provedor local ou o Kubernetes de qualquer nuvem —
com um console guiado no lugar de recursos do operator escritos à mão; quando
os dados precisam ficar no seu país e você não quer uma conta que varia com o
dólar; e quando um cluster de três servidores é o tamanho de que precisa, não
três hosts de 128 GB.

**O Amazon OpenSearch Service está à frente** quando você já está na AWS e não
quer operar nada: zonas de disponibilidade e SLA gerenciados, tiers warm e
cold, mudanças blue/green e os serviços de ingestão da AWS.

**O Elastic Cloud Enterprise está à frente** quando você padronizou no Elastic
Stack, precisa de tiers de dados, autoscaling e restauração pela interface em
muitos deployments, tem os hosts que ele pede e uma assinatura Enterprise.

**Onde o VeloxSearch ainda está chegando** — dito com todas as letras para
ninguém descobrir do pior jeito: sem restauração pela interface, sem tiers de
dados, sem autoscaling, sem posicionamento por zona, sem parar/iniciar, console
com um único admin e sem SSO, só amd64, e uma API do console ainda não
documentada para uso público. O [roadmap](ROADMAP.md) diz quais destes estão em
andamento.

## Fontes

As mesmas da [versão em inglês](COMPARISON.md#sources), consultadas em
2026-12-02.

*Amazon OpenSearch Service, AWS, Elastic, Elasticsearch, Kibana e Elastic Cloud
Enterprise são marcas de seus respectivos donos, citadas aqui apenas para
comparação. O VeloxSearch não tem vínculo com a Amazon nem com a Elastic.*
