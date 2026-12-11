# Design de Arquitetura

## Visão Geral

A solução implanta o Moodle 4.x em uma instância EC2 (`t3.micro`) rodando Docker na AWS, conectada a um banco de dados gerenciado RDS PostgreSQL 15 (`db.t3.micro`) em subnet privada. Toda a infraestrutura é provisionada via Terraform na região `us-east-1`, respeitando as restrições do AWS Learn Lab — sem criação de IAM roles, Route 53, ACM ou CloudFront.

O Moodle é executado como container Docker na EC2, construído a partir do `Dockerfile` do próprio projeto. O script `user_data.sh` é responsável por instalar o Docker, construir a imagem e subir o container automaticamente no primeiro boot da instância, sem necessidade de intervenção manual.

A conexão entre o Moodle e o banco de dados ocorre pela rede interna da VPC — a EC2 acessa o RDS pela porta 5432 através da subnet privada. O RDS não possui IP público e só aceita conexões originadas do Security Group da EC2, garantindo que o banco de dados nunca seja exposto diretamente à internet.

O acesso externo ao Moodle se dá pela porta 80 do DNS público da EC2 gerado automaticamente pela AWS (`ec2-X-X-X-X.compute-1.amazonaws.com`).

---

## Diagrama de Arquitetura

```
                        Internet
                           │
                           ▼
                  ┌─────────────────┐
                  │ Internet Gateway │
                  └────────┬────────┘
                           │
              ┌────────────▼─────────────────────────────┐
              │           VPC — 10.0.0.0/16               │
              │                                           │
              │  ┌─────────────────────────────────────┐  │
              │  │  Subnet Pública — 10.0.1.0/24       │  │
              │  │  us-east-1a                         │  │
              │  │                                     │  │
              │  │  ┌──────────────────────────────┐   │  │
              │  │  │  Security Group EC2           │   │  │
              │  │  │  Ingresso: TCP 80 (0.0.0.0/0) │   │  │
              │  │  │  Ingresso: TCP 22 (IP restrito)│   │  │
              │  │  │                               │   │  │
              │  │  │  EC2 t3.micro                 │   │  │
              │  │  │  Amazon Linux 2023            │   │  │
              │  │  │  Docker + Moodle 4.x          │   │  │
              │  │  └──────────────┬────────────────┘   │  │
              │  └─────────────────│─────────────────────┘  │
              │                   │ PostgreSQL :5432        │
              │  ┌────────────────▼────────────────────┐  │
              │  │  Subnet Privada A — 10.0.2.0/24     │  │
              │  │  us-east-1a                         │  │
              │  │                                     │  │
              │  │  ┌──────────────────────────────┐   │  │
              │  │  │  Security Group RDS           │   │  │
              │  │  │  Ingresso: TCP 5432           │   │  │
              │  │  │  Origem: SG EC2 apenas        │   │  │
              │  │  │                               │   │  │
              │  │  │  RDS PostgreSQL 15            │   │  │
              │  │  │  db.t3.micro — 20 GB gp2     │   │  │
              │  │  │  publicly_accessible = false  │   │  │
              │  │  └──────────────────────────────┘   │  │
              │  └─────────────────────────────────────┘  │
              │                                           │
              │  ┌─────────────────────────────────────┐  │
              │  │  Subnet Privada B — 10.0.3.0/24     │  │
              │  │  us-east-1b (exigida pelo RDS       │  │
              │  │  Subnet Group — sem instância ativa)│  │
              │  └─────────────────────────────────────┘  │
              └───────────────────────────────────────────┘
```

---

## Decisões de Design

| Componente | Escolha | Justificativa |
|---|---|---|
| Tipo de instância EC2 | `t3.micro` | Recursos suficientes para o Moodle em ambiente educacional; tipo `t3` disponível e de menor custo no AWS Learn Lab |
| Engine do banco de dados | RDS PostgreSQL 15 | Compatibilidade direta com o ambiente Docker local (`postgres:15`); suporte nativo no AWS Learn Lab |
| Classe da instância RDS | `db.t3.micro` | Menor classe disponível no Learn Lab; minimiza consumo de créditos para ambiente de estudo |
| AMI da EC2 | Amazon Linux 2023 | AMI mantida pela AWS com suporte a Docker via `dnf`; compatível com o `user_data.sh` do projeto |
| Topologia de rede | 1 subnet pública + 2 privadas | EC2 na subnet pública para acesso HTTP/SSH; RDS nas subnets privadas por segurança; 2 AZs distintas são obrigatórias para o `aws_db_subnet_group` |
| Acesso IAM na EC2 | LabRole via data source | O AWS Learn Lab não permite criar IAM roles; o `LabInstanceProfile` pré-existente é referenciado via `data "aws_iam_instance_profile"` |
| Imagem Docker | Build local do Dockerfile | A imagem `bitnami/moodle` foi removida do Docker Hub gratuito; a solução usa o `Dockerfile` do próprio projeto, garantindo consistência com o ambiente local |

---

## Componentes

### VPC

VPC principal com CIDR `10.0.0.0/16`, região `us-east-1`. `enable_dns_hostnames = true` para que a EC2 receba um DNS público automático da AWS. `enable_dns_support = true` para resolução de nomes internos na VPC, necessário para a EC2 resolver o endpoint do RDS.

### Subnets

| Nome | Tipo | CIDR | AZ | Recurso hospedado |
|---|---|---|---|---|
| `moodle-challenge-subnet-public` | Pública | `10.0.1.0/24` | `us-east-1a` | EC2 |
| `moodle-challenge-subnet-private-a` | Privada | `10.0.2.0/24` | `us-east-1a` | RDS (instância ativa) |
| `moodle-challenge-subnet-private-b` | Privada | `10.0.3.0/24` | `us-east-1b` | RDS Subnet Group (segunda AZ obrigatória) |

### Internet Gateway e Route Table

O Internet Gateway (`moodle-challenge-igw`) está associado à VPC e é o ponto de saída para a internet. A Route Table pública (`moodle-challenge-rt-public`) tem uma rota `0.0.0.0/0 → IGW` e está associada à subnet pública via `aws_route_table_association`. As subnets privadas não têm route table associada ao IGW — o tráfego delas não sai para a internet.

### Security Group — EC2

| Direção | Protocolo | Porta | Origem |
|---|---|---|---|
| Ingresso | TCP | 80 | `0.0.0.0/0` (HTTP público) |
| Ingresso | TCP | 22 | CIDR do usuário (SSH restrito) |
| Egresso | Todos | Todos | `0.0.0.0/0` |

### Security Group — RDS

| Direção | Protocolo | Porta | Origem |
|---|---|---|---|
| Ingresso | TCP | 5432 | Security Group da EC2 (não CIDR) |
| Egresso | Todos | Todos | `0.0.0.0/0` |

### Instância EC2

Instância `t3.micro` com AMI Amazon Linux 2023 (mais recente, resolvida via data source). Localizada na subnet pública com IP público automático. Volume EBS de 20 GB gp3. Usa o `LabInstanceProfile` via data source para acesso a serviços AWS sem expor credenciais. O `user_data.sh` é injetado via `templatefile()` com as variáveis de conexão do RDS e executa no primeiro boot: instala Docker via `dnf`, instala Docker Compose v2, escreve o `Dockerfile` e o `docker-compose.yml` em `/opt/moodle/`, cria o `.env` com as credenciais do RDS e faz o build e sobe o Moodle com `docker build` e `docker run`.

### RDS PostgreSQL

Instância `db.t3.micro` com engine PostgreSQL 15, 20 GB de armazenamento `gp2`. `publicly_accessible = false` — só acessível pela EC2 dentro da VPC. `skip_final_snapshot = true` para permitir destruição sem snapshot no ambiente de lab. Associada ao DB Subnet Group que cobre as duas subnets privadas em AZs distintas.

---

## Segurança

- **Isolamento de rede**: o RDS está em subnets privadas sem rota para a internet. Mesmo que o Security Group fosse permissivo, não há caminho de rede para acesso externo direto.
- **Menor privilégio nos Security Groups**: o SG do RDS aceita conexões na porta 5432 somente originadas do SG da EC2 — não usa CIDR aberto. O SG da EC2 restringe SSH ao CIDR específico do desenvolvedor.
- **Credenciais**: a senha do banco é declarada como `sensitive = true` no Terraform, impedindo exposição no output do `plan`. Os valores reais ficam no `terraform.tfvars`, que está no `.gitignore` e nunca é commitado.
- **IAM sem criação de recursos**: nenhum `aws_iam_role` ou `aws_iam_instance_profile` é criado. O `LabInstanceProfile` é referenciado via data source, seguindo a restrição do AWS Learn Lab.
- **SSH restrito**: a variável `ssh_allowed_cidr` não tem valor default — o usuário é obrigado a informar seu IP, evitando `0.0.0.0/0` por acidente.

---

## Escalabilidade

No ambiente atual do AWS Learn Lab, a arquitetura usa uma única EC2 e um RDS `db.t3.micro` sem Multi-AZ — suficiente para fins educacionais mas sem alta disponibilidade.

Em um ambiente de produção real, as evoluções seriam:

- **EC2 → Auto Scaling Group + Application Load Balancer**: múltiplas instâncias EC2 distribuídas em AZs distintas, com o ALB distribuindo o tráfego HTTP.
- **RDS Multi-AZ**: habilitar `multi_az = true` no `aws_db_instance` para failover automático em caso de falha da AZ primária.
- **HTTPS**: adicionar ACM + ALB com listener na porta 443 e certificado SSL gerenciado.
- **DNS personalizado**: Route 53 com registro apontando para o ALB, eliminando dependência do DNS público da EC2.
- **Storage compartilhado**: substituir volumes Docker locais por EFS (Elastic File System) para que múltiplas instâncias EC2 compartilhem os arquivos do Moodle.

---

## Custo Estimado

| Serviço | Tipo/Configuração | Custo estimado (USD/mês) |
|---|---|---|
| EC2 | `t3.micro`, On-Demand, 730h | ~$8,47 |
| RDS PostgreSQL | `db.t3.micro`, 20 GB gp2, 730h | ~$25,92 |
| Armazenamento EBS (EC2) | 20 GB gp3 | ~$1,60 |
| Transferência de dados | 1 GB saída | ~$0,09 |
| **Total estimado** | | **~$36,08** |

> Valores estimados para a região `us-east-1` com uso contínuo (730h/mês). Gere sua estimativa personalizada em [calculator.aws](https://calculator.aws/) e adicione o link aqui.
