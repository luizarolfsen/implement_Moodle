# Requirements Document

## Introduction

Este documento especifica os requisitos do **Entregável 1 — Ambiente Docker Local** do Moodle Docker AWS Challenge (Disciplina de DevOps, ADS 2026.2, UniFAAT). O objetivo é executar o Moodle 4.1 com PostgreSQL 15 localmente via Docker Compose, de forma que o ambiente inicie sem configuração manual adicional, seja acessível em `http://localhost:8080`, e persista dados entre reinicializações. Vale 20 pontos (20% da nota total) conforme a rubrica em `docs/evaluation-rubric.md`.

### Resumo da sessão de implementação

Durante a sessão em que o Entregável 1 foi concluído, as seguintes decisões e dificuldades foram registradas:

1. **Configuração do `.env`**: o arquivo `docker/.env.example` foi copiado para `docker/.env` e as variáveis foram preenchidas: `POSTGRES_DB=moodle`, `POSTGRES_USER=moodle`, `POSTGRES_PASSWORD=postgres123`, `MOODLE_USERNAME=luiza`, `MOODLE_PASSWORD=Luiza1234!`, `MOODLE_SITE_NAME=Moodle Challenge`.

2. **Correção do `docker-compose.yml`**: os dois serviços (`db` e `moodle`) referenciavam `env_file: .env.example` no template original. A referência foi trocada para `.env` para que as variáveis reais fossem carregadas.

3. **Primeira tentativa de subida**: `docker compose up -d` executado dentro do diretório `docker/`. O instalador web do Moodle ficou acessível em `http://localhost:8080`.

4. **Erro de extensão PHP**: durante o instalador web, ao selecionar PostgreSQL como banco e informar os dados de conexão (`host=db`, `porta=5432`, `banco=moodle`, `usuário=moodle`, `senha=postgres123`), o instalador retornou erro: *"PHP não configurado com extensão PGSQL"*. A causa raiz foi que o `Dockerfile` instalava apenas `pdo_pgsql` (driver PDO) mas não a extensão nativa `pgsql`, exigida explicitamente pelo instalador web do Moodle.

5. **Correção do `Dockerfile`**: a extensão `pgsql` foi adicionada à lista do `docker-php-ext-install`, ao lado de `pdo_pgsql`. A imagem foi reconstruída com `docker compose build --no-cache` e os containers foram reiniciados.

6. **Conclusão da instalação**: com a imagem corrigida, a instalação pelo instalador web foi concluída com sucesso.

7. **Validação de persistência**: `docker compose restart` foi executado e confirmou-se que os dados do Moodle (cursos, usuário admin) permaneceram nos volumes nomeados `db_data`, `moodle_data` e `moodle_www`.

---

## Glossary

- **Compose_Stack**: conjunto de serviços definidos em `docker/docker-compose.yml`, gerenciados pelo Docker Compose v2.
- **DB_Service**: serviço `db` do Compose_Stack, executando a imagem `postgres:15`.
- **Moodle_Service**: serviço `moodle` do Compose_Stack, construído a partir de `docker/Dockerfile`.
- **Moodle_Image**: imagem Docker construída pelo `docker/Dockerfile` a partir de `php:8.1-apache` com as extensões PHP obrigatórias para o Moodle 4.1.
- **Env_File**: arquivo `docker/.env` contendo as variáveis de ambiente do ambiente local; não deve ser versionado.
- **Moodle_Volumes**: volumes Docker nomeados `db_data`, `moodle_data` e `moodle_www`, responsáveis pela persistência dos dados.
- **Healthcheck**: sonda configurada no DB_Service para verificar se o PostgreSQL aceita conexões antes de liberar o Moodle_Service.

---

## Requirements

### Requirement 1: Arquivo de composição válido e presente

**User Story:** As a professor, I want the `docker-compose.yml` file to be present and syntactically valid, so that I can verify the deliverable without manual fixes.

#### Acceptance Criteria

1. THE Compose_Stack SHALL define um arquivo `docker/docker-compose.yml` presente no repositório.
2. WHEN o comando `docker compose config --quiet` for executado no diretório `docker/`, THE Compose_Stack SHALL concluir sem erros de sintaxe ou de referência a variáveis obrigatórias ausentes.
3. THE Compose_Stack SHALL declarar os serviços `db` e `moodle` com as chaves `image`/`build`, `restart`, `env_file` e `volumes` preenchidas.

---

### Requirement 2: Inicialização dos containers

**User Story:** As a developer, I want all containers to reach the `running` state after `docker compose up -d`, so that the environment is usable without manual intervention.

#### Acceptance Criteria

1. WHEN o comando `docker compose up -d` for executado no diretório `docker/` com o arquivo `docker/.env` presente, THE Compose_Stack SHALL iniciar os serviços `db` e `moodle` atingindo o estado `running` em até 5 minutos.
2. WHILE o DB_Service não atingir o estado `healthy` conforme o Healthcheck configurado, THE Moodle_Service SHALL aguardar antes de iniciar, respeitando a condição `depends_on: db: condition: service_healthy`.
3. IF o DB_Service não atingir o estado `healthy` após 5 tentativas do Healthcheck com intervalo de 30 segundos, THEN THE Compose_Stack SHALL registrar o erro nos logs do serviço `db` acessíveis via `docker compose logs db`.

---

### Requirement 3: Acessibilidade HTTP do Moodle

**User Story:** As a professor, I want `http://localhost:8080` to return HTTP 200 with the Moodle interface, so that I can confirm the application is running correctly.

#### Acceptance Criteria

1. WHEN os serviços do Compose_Stack estiverem no estado `running`, THE Moodle_Service SHALL responder a requisições HTTP na porta 8080 do host com código de status HTTP 200.
2. WHEN uma requisição GET for enviada para `http://localhost:8080`, THE Moodle_Service SHALL retornar um corpo HTML contendo a interface do Moodle (página de login ou dashboard).
3. THE Moodle_Image SHALL conter as extensões PHP `pgsql`, `pdo_pgsql`, `mbstring`, `curl`, `zip`, `simplexml`, `intl`, `gd`, `opcache` e `sodium`, conforme os requisitos do Moodle 4.1 documentados em `https://moodledev.io/docs/gettingstarted/requirements`.

---

### Requirement 4: Persistência de dados entre reinicializações

**User Story:** As a developer, I want Moodle data to persist across container restarts, so that the installation does not need to be repeated after a `docker compose restart`.

#### Acceptance Criteria

1. THE Compose_Stack SHALL declarar três volumes nomeados: `db_data` (montado em `/var/lib/postgresql/data` no DB_Service), `moodle_data` (montado em `/var/www/html` no Moodle_Service) e `moodle_www` (montado em `/var/moodledata` no Moodle_Service).
2. WHEN o comando `docker compose restart` for executado após a instalação do Moodle, THE Moodle_Service SHALL continuar respondendo em `http://localhost:8080` com a interface completa do Moodle sem exigir nova instalação.
3. WHEN o comando `docker compose restart` for executado, THE DB_Service SHALL reter todos os dados do banco de dados gravados durante a sessão anterior.

---

### Requirement 5: Isolamento de credenciais

**User Story:** As a professor evaluating security practices, I want sensitive credentials to remain outside the repository, so that the student demonstrates secure credential management.

#### Acceptance Criteria

1. THE Env_File (`docker/.env`) SHALL estar listado no `.gitignore` do repositório, de modo que o arquivo não seja rastreado pelo Git.
2. THE Compose_Stack SHALL carregar variáveis de ambiente exclusivamente do Env_File via diretiva `env_file: .env` em cada serviço, sem definir valores literais de senhas diretamente nas chaves `environment` do `docker-compose.yml`.
3. IF o Env_File estiver ausente do diretório `docker/` no momento de execução do `docker compose up -d`, THEN THE Compose_Stack SHALL falhar com mensagem de erro indicando variáveis de ambiente ausentes, impedindo a subida com credenciais indefinidas.
4. WHERE o repositório for inspecionado com `git log --all -S "postgres123"`, THE Compose_Stack SHALL retornar zero ocorrências de credenciais literais commitadas.

---

### Requirement 6: Dockerfile com extensões PHP obrigatórias

**User Story:** As a developer, I want the Dockerfile to install all required PHP extensions, so that the Moodle installer completes without extension errors.

#### Acceptance Criteria

1. THE Moodle_Image SHALL ser construída a partir da imagem base `php:8.1-apache`.
2. THE Moodle_Image SHALL instalar a extensão PHP nativa `pgsql` (via `docker-php-ext-install pgsql`) além do driver `pdo_pgsql`, pois o instalador web do Moodle exige ambas.
3. WHEN o comando `docker compose build` for executado no diretório `docker/`, THE Moodle_Image SHALL ser construída sem erros de compilação de extensões PHP.
4. THE Moodle_Image SHALL configurar o PHP com `max_input_vars=5000`, `post_max_size=128M`, `upload_max_filesize=128M`, `memory_limit=256M` e `max_execution_time=300` para suportar os formulários longos e uploads de plugins do Moodle.
