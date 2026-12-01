# Observabilidade — métricas, Prometheus e Grafana

A etapa 1 instrumentou as aplicações e disponibilizou métricas dos componentes no `compose.yaml`, com `production`. A etapa 2 adiciona Prometheus e Grafana, coletando somente essas métricas e provisionando quatro dashboards. Não adiciona instrumentação, métricas de negócio, alertas, logs ou tracing. O modo IDE, `compose.dev.yaml` e `.env.dev.example` continuam sem essa infraestrutura; os consumidores permanecem sem HTTP fora de `production`.

## Preparar e executar

Pré-requisitos: Docker com contêineres Linux e Compose v2. Execute na raiz do projeto. O setup normal não exige PowerShell, cliente mc ou geração de token MinIO.

1. Se ainda não existir, copie `.env.example` para `.env`. Se já existir, preserve suas configurações. Preencha `KEYCLOAK_CLIENT_SECRET` conforme o README, `POSTGRES_METRICS_PASSWORD` com uma senha dedicada e `GRAFANA_ADMIN_PASSWORD` com a senha inicial desejada para Grafana. As duas senhas são obrigatórias para validar o Compose. Mantenha `SPRING_PROFILES_ACTIVE=production`. Não versione o `.env`.
2. Inicie o ambiente completo:

```bash
docker compose up --build -d
```

Com volume PostgreSQL vazio, a imagem executa automaticamente `infra/observability/postgres-metrics.sql`, montado em `/docker-entrypoint-initdb.d/10-postgres-metrics.sql`, antes de liberar o banco para os dependentes. O SQL recebe as variáveis do container e cria o usuário dedicado de métricas. Em volumes já inicializados, o init não é reaplicado; se o usuário ainda não existir, siga a seção de banco existente abaixo.

MinIO inicia com métricas públicas e Prometheus lê diretamente `/etc/prometheus/prometheus.yml`, sem token, renderização ou script de entrada auxiliar. Grafana carrega a fonte de dados e os quatro dashboards pelo provisioning existente. Durante a subida, alguns alvos podem ficar DOWN até terminarem de iniciar; a coleta se recupera automaticamente.

Acesse [Grafana](http://localhost:3000), usuário `admin` (ou `GRAFANA_ADMIN_USER`), com a senha inicial definida em `GRAFANA_ADMIN_PASSWORD`. [Prometheus](http://localhost:9090/targets) permite conferir os nove alvos. Variáveis exportadas no ambiente têm precedência sobre o `.env`.

Se o Docker está em servidor remoto, execute na sua máquina e mantenha o túnel aberto:

```bash
ssh -N -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 usuario@servidor
```

Depois abra os endereços localhost acima. As interfaces Prometheus/Grafana ficam no loopback do servidor. As portas dos demais componentes continuam como antes. Este procedimento configura observabilidade no Compose completo; não transforma os demais componentes em uma implantação pública de produção.

Ao atualizar uma instalação anterior, remova `MINIO_METRICS_TOKEN` e `MINIO_PROMETHEUS_AUTH_TYPE` do `.env` e do ambiente exportado. O Compose fixa o modo de métricas MinIO em `public`, inclusive se a variável antiga ainda estiver presente. Não é necessário gerar JWT ou executar os scripts auxiliares antigos.

As métricas dos listeners aparecem após o consumo normal de mensagens e os buckets HTTP após requisições reais da aplicação. O setup não gera esse tráfego.

## Variáveis locais

| Variável | Valor de referência | Uso |
|---|---|---|
| `POSTGRES_METRICS_USER` | `wonder_metrics` | Login dedicado, diferente do usuário da aplicação |
| `POSTGRES_METRICS_PASSWORD` | preencher localmente | Senha de monitoramento; nunca na URI de conexão |
| `KC_METRICS_ENABLED` | `true` | Métricas nativas do Keycloak |
| `KC_HEALTH_ENABLED` | `true` | Saúde na interface de gerenciamento |
| `PROMETHEUS_HTTP_PORT` | `9090` | Porta local da interface Prometheus |
| `GRAFANA_HTTP_PORT` | `3000` | Porta local do Grafana |
| `GRAFANA_ADMIN_USER` | `admin` | Usuário administrativo inicial |
| `GRAFANA_ADMIN_PASSWORD` | preencher localmente | Senha inicial, via `.env` ou ambiente; sem arquivo separado |

O exporter recebe `DATA_SOURCE_URI`, `DATA_SOURCE_USER` e `DATA_SOURCE_PASS` separados. O PostgreSQL recebe `POSTGRES_METRICS_USER` e `POSTGRES_METRICS_PASSWORD` para o init e para eventual execução manual do SQL. As senhas `POSTGRES_METRICS_PASSWORD` e `GRAFANA_ADMIN_PASSWORD` são sobrescritas com vazio nas aplicações, pois elas usam o `.env` comum via `env_file`. Grafana recebe sua senha como `GF_SECURITY_ADMIN_PASSWORD`.

Não versione `.env` nem segredos. O `.env` está excluído do Git e do contexto de build. Não compartilhe a saída completa de `docker compose config`, que contém valores resolvidos; use `docker compose config -q` para validar sem imprimi-los.

## Contrato interno de coleta

| Componente | Endpoint na rede do Compose | Origem / exemplos de séries | Autenticação |
|---|---|---|---|
| `core` | `http://core:9091/actuator/prometheus` | Micrometer: `jvm_memory_used_bytes`, `process_uptime_seconds`, `hikaricp_connections`, `http_server_requests_seconds_bucket` | Sem token, somente rede interna |
| `notification` | `http://notification:9091/actuator/prometheus` | JVM/processo, `spring_rabbitmq_listener_seconds_count` após consumo | Sem token, somente rede interna |
| `worker` | `http://worker:9091/actuator/prometheus` | JVM/processo, `spring_rabbitmq_listener_seconds_count` após consumo | Sem token, somente rede interna |
| `postgres` | `http://postgres-exporter:9187/metrics` | `pg_up`, `pg_stat_database_xact_commit` | HTTP interno sem token; conexão SQL com usuário dedicado |
| `rabbitmq` | `http://rabbitmq:15692/metrics` | Métricas agregadas, `rabbitmq_build_info` | Sem token, somente rede interna |
| `filas` | `http://rabbitmq:15692/metrics/per-object` | `rabbitmq_queue_messages_ready`, `rabbitmq_queue_messages_unacked`, `rabbitmq_queue_consumers`, incluindo DLQs | Sem token, somente rede interna |
| `keycloak` | `http://keycloak:9000/metrics` | Métricas nativas, `jvm_memory_used_bytes` | Sem token, somente rede interna |
| `minio` | `http://minio:9000/minio/v2/metrics/cluster` | Métricas nativas `minio_*` | Sem token; métricas públicas na porta S3 já publicada |
| `docker` | `http://cadvisor:8080/metrics` | `container_cpu_usage_seconds_total`, `container_memory_usage_bytes` | Sem token, somente rede interna |

Os três módulos têm a tag `application=core|notification|worker`. Em `production`, somente `health` e `prometheus` são expostos na porta 9091; detalhes de saúde e descoberta de endpoints ficam desabilitados. `/actuator/prometheus` não é servido na porta pública 8080. As rotas protegidas continuam exigindo Bearer token com introspecção. Os consumidores também possuem um servidor servlet principal no contêiner, sem publicação de porta e sem API de negócio.

Os endpoints de métricas/exporters não são publicados no host. Somente as interfaces novas de Prometheus/Grafana são publicadas em `127.0.0.1`, nas portas configuradas. As portas de infraestrutura e de negócio já existentes são preservadas. A exceção de acesso pelo host é o caminho S3 do MinIO, cuja porta já era publicada: suas métricas agora são acessíveis sem token por quem alcançar essa porta. Isso não libera acesso anônimo ao console, buckets ou objetos privados, nem altera links assinados. O realm e a imagem do Keycloak não são alterados. RabbitMQ continua com `rabbitmq_management` e adiciona `rabbitmq_prometheus` por arquivo versionado.

## Banco existente e rotação de credenciais

O arquivo `infra/observability/postgres-metrics.sql` permanece no repositório e montado no container. Ele cria o login quando ausente, atualiza a senha e atribui `CONNECT` ao banco atual e `pg_monitor`, sem superusuário, criação de bancos, criação de roles ou replicação. Rejeita usuário/senha vazios e usuário igual ao administrador ou `postgres` antes de alterar roles. Pode ser repetido sem apagar dados ou alterar schema de domínio.

Para provisionar um banco antigo, preencha as variáveis de métricas no `.env` e execute:

```bash
docker compose up -d --wait postgres
docker compose exec -T postgres sh -c 'exec psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /docker-entrypoint-initdb.d/10-postgres-metrics.sql'
docker compose up -d postgres-exporter
```

O primeiro comando aplica o mount e as variáveis novos; se precisar recriar o container, interrompe brevemente as conexões e preserva o volume. O segundo executa explicitamente o mesmo SQL usado no init. O `sh -c` apenas expande as variáveis dentro do container Linux, sem arquivo shell adicional ou dependência no host; as aspas simples funcionam em Bash e PowerShell 7. O SQL lê as credenciais de métricas pelo ambiente, sem senhas na linha de comando.

Para trocar a senha de métricas, altere `POSTGRES_METRICS_PASSWORD` no `.env` e repita a sequência acima: o container PostgreSQL recebe o ambiente atualizado, o SQL aplica a senha na role e o exporter é atualizado pelo Compose. Apenas mudar o `.env` ou reiniciar o PostgreSQL não altera senhas de roles já persistidas.

As credenciais administrativas e o banco configurados precisam corresponder ao volume existente; mudar `POSTGRES_PASSWORD` também não redefine a senha do administrador em um volume antigo. Não remova volumes para aplicar esta configuração.

Se o init falhar, o volume pode já estar parcialmente inicializado. Reiniciar não garante nova execução dos scripts: corrija a configuração e, com o banco disponível, execute o SQL manualmente conforme o procedimento acima. O healthcheck usa TCP para não considerar o servidor temporário do init como banco pronto.

## Testes em ambiente separado

Execute os testes em desenvolvimento ou CI, separados da instância de produção. O setup de produção não executa ações de teste, consultas de validação ou geração de tráfego. Os testes Java permanecem em `src/test` e não são executados pelas aplicações em produção.

Testes pertinentes:

```powershell
.\mvnw.cmd -B -ntp -pl core,notification,worker -am '-Dtest=Observabilidade*Test,*ServiceTest,*ListenerTest,*ApplicationTests' '-Dsurefire.failIfNoSpecifiedTests=false' test
docker compose config -q
docker compose -f compose.dev.yaml --env-file .env.dev config -q
```

## cAdvisor e Docker Desktop

O cAdvisor usa mounts somente leitura de `/`, `/sys`, `/var/lib/docker`, socket Docker e socket containerd. Os sockets dão acesso às APIs locais do runtime mesmo montados como somente leitura; mantenha esse serviço na rede interna. Não se habilita API TCP do Docker nem modo `privileged`. CPU e memória são identificadas pelos labels `container_label_com_docker_compose_service` e `container_label_com_docker_compose_project`, além do identificador do contêiner. Não há `container_name`, exigência de réplicas adicionais ou coleta de variáveis de ambiente dos contêineres.

A referência é Docker Linux. No Docker Desktop, os caminhos pertencem à VM Linux, não ao sistema de arquivos do Windows. Acesso a cgroups, sockets e estatísticas depende do backend e das configurações do Desktop; não aceite métricas apenas do cAdvisor ou da raiz como validação das aplicações. Se o socket containerd do host estiver em outro caminho, ajuste o mount correspondente ao runtime antes de executar. Não altere o armazenamento do daemon nem apague dados para contornar uma falha de coleta.

Versões fixadas para esta entrega: `quay.io/prometheuscommunity/postgres-exporter:v0.17.1`, `ghcr.io/google/cadvisor:0.54.0`. A versão do exporter [inclui PostgreSQL 15 na matriz de testes](https://github.com/prometheus-community/postgres_exporter/tree/v0.17.1). O cAdvisor 0.54.0 [incorpora suporte ao containerd snapshotter](https://github.com/google/cadvisor/releases/tag/v0.54.0), necessário para o armazenamento deste Docker Desktop; a 0.52.1 não identificou os contêineres nesse host. O servidor MinIO de julho/2025 mantém o [contrato de métricas v2 documentado](https://github.com/minio/minio/blob/RELEASE.2025-07-23T15-54-02Z/docs/metrics/prometheus/README.md).

## Histórico da validação inicial

Antes da simplificação do script operacional, em 27/11/2026, a verificação completa passou em uma instância Compose isolada, com volumes próprios, no Docker Desktop 28.2.2 (backend Linux/containerd). Foram observadas métricas dos nove alvos da matriz, histogramas HTTP e CPU/memória das três aplicações, com identificação por serviço. O cAdvisor está restrito à coleta de CPU e memória, sem exigir privilégios adicionais.

Uma mensagem válida de exportação foi publicada na exchange existente, consumida pelo worker, armazenada no MinIO e encaminhada à notificação, com um e-mail recebido no MailHog. A verificação gerou tráfego HTTP no core. A API recusou acesso sem token com 401 e recusou a service account real do Keycloak sem role ADMIN com 403. O provisionamento PostgreSQL foi repetido sobre o banco já migrado: a contagem de prestadores permaneceu igual e a role de métricas continuou sem superusuário, com `pg_monitor`. O token MinIO funcionou e a consulta sem token foi recusada.

A suíte pertinente passou com 216 testes (123 core, 49 notification e 44 worker), sem falhas ou testes ignorados. Os dois testes de inicialização dos consumidores foram também executados explicitamente com `development`, confirmando ausência de servidor web e registry Prometheus. Os dois Composes passaram na validação de configuração. Não foi executada a suíte completa do repositório. A instância isolada foi encerrada após a validação; o `.env` pessoal e os volumes existentes foram preservados.

## Revisão de encerramento em 29/11/2026

A mudança OpenSpec `add-observability-metrics-endpoints` concluiu os quatro artefatos e as 16 tarefas. Seus nove requisitos foram sincronizados para `openspec/specs/docker-component-metrics/spec.md`, que passa a registrar o contrato da primeira etapa.

Na revisão, a suíte pertinente foi executada novamente com sucesso: 216 testes (123 core, 49 notification e 44 worker), sem falhas, erros ou testes ignorados. Os dois Composes passaram na validação de configuração. Consultas internas aos nove alvos confirmaram métricas reais, incluindo `pg_up 1`, métricas por fila e CPU/memória de core, notification e worker identificados individualmente. O MinIO respondeu com métricas ao token local e recusou a consulta sem token com HTTP 403. Essa revisão não repetiu a publicação de mensagens nem o provisionamento do banco realizados na validação inicial.

As seis variáveis locais de observabilidade estavam preenchidas, e o arquivo de token existia e estava ignorado pelo Git. O `.env` e o token não foram alterados. Foi removida a senha padrão fixa do exporter: agora o Compose exige `POSTGRES_METRICS_PASSWORD` preenchida, conforme o procedimento de preparação. A validação estrita de todas as specs e mudanças OpenSpec passou.

## Etapa 2 — coleta e dashboards

Configuração: `infra/observability/prometheus/prometheus.yml`. Coleta a cada 15 segundos, timeout de 10 segundos e retenção de sete dias no volume `prometheus_data`. Grafana usa `grafana_data` para sua configuração persistente e lê os JSONs versionados em `infra/observability/grafana/dashboards`. As versões fixadas são [Prometheus 3.5.1](https://github.com/prometheus/prometheus/releases/tag/v3.5.1) e [Grafana 12.1.1](https://github.com/grafana/grafana/releases/tag/v12.1.1), validadas no Compose.

O job RabbitMQ agregado descarta `rabbitmq_queue_*`; o job por objeto mantém somente essas famílias. Assim ready/unacked/consumidores não ficam duplicados. ACKs e reentregas são globais, enquanto publicação é por fila quando o broker expõe a série. O YAML versionado é carregado diretamente pelo entrypoint padrão do Prometheus. O job MinIO não envia cabeçalho de autorização e consulta o mesmo endpoint v2 sem JWT.

Grafana provisiona uma fonte Prometheus de UID `wonder-prometheus` e a pasta Wonder com quatro dashboards:

| Dashboard | Conteúdo e filtros |
|---|---|
| **01 · Visão geral** | Coleta por alvo; req/s, 5xx e p95 do core; DLQs, tráfego HTTP, filas aguardando e confirmações globais. Nove painéis, sem filtros desnecessários. |
| **02 · Aplicações** | HTTP sempre do core; JVM e JDBC filtrados por aplicação/instância Micrometer; CPU/memória filtrados por aplicação/projeto Docker. Pool sem datasource permanece sem dados. |
| **03 · Processamento assíncrono** | Filtro de fila para ready/unacked, publicação, consumidores e DLQs; filtro de aplicação para listeners. ACK/reentrega são globais e independem desses filtros. |
| **04 · Infraestrutura** | Seções recolhíveis PostgreSQL, RabbitMQ, Keycloak, MinIO, contêineres e coleta. Projeto Docker filtra somente contêineres. |

Todos começam na última hora, atualizam a cada 30 segundos e têm links que preservam o intervalo de tempo. Grafana abre na Visão geral. Os dashboards são mantidos pelos JSONs versionados; o provider verifica alterações a cada 30 segundos e a UI não salva modificações sobre eles. Isso segue o [provisionamento de dashboards Grafana](https://grafana.com/docs/grafana/latest/administration/provisioning/).

### Interpretação e limites

- `up` indica sucesso de coleta, não disponibilidade funcional ponta a ponta. `pg_up` confirma a conexão SQL do exporter.
- Percentis HTTP usam os buckets existentes. Sem requisições, p95 e percentual de erros ficam sem valor medido; as lacunas não são preenchidas artificialmente com zero.
- Os timers dos listeners aparecem após uso normal. Duração é a média de execução, sem espera na fila nem p95. Falhas de listener não equivalem à quantidade de mensagens em DLQ.
- Keycloak exclui `/metrics` e health dos gráficos HTTP; é necessário uso normal para aparecer tráfego relevante.
- MinIO mostra capacidade, dados armazenados, rejeições S3 e requisições aguardando. O endpoint atual não expõe um contador geral de operações S3 por API nesse ambiente. Não foi criado um novo endpoint para completar gráficos. Dados armazenados dependem da atualização do scanner.
- Publicação RabbitMQ pode ficar sem série até o uso da fila. Confirmação de consumo não comprova entrega de e-mail ao destinatário.
- cAdvisor coleta apenas CPU e memória. CPU é exibida em núcleos consumidos. Os gráficos usam projeto/serviço/nome de contêiner, sem equiparar `instance` do cAdvisor à instância Micrometer.
- Os nove alvos usam DNS estático do Compose. Descoberta e comparação de réplicas adicionais permanecem fora desta etapa.

### Operação e validação

```powershell
docker compose config -q
docker compose exec -T prometheus promtool check config /etc/prometheus/prometheus.yml
docker compose logs --tail 50 prometheus grafana
```

Em Prometheus, consulte `up`, `pg_up`, `rabbitmq_queue_messages_ready{job="rabbitmq-queues"}` e `http_server_requests_seconds_bucket{job="core"}`. Em Grafana, confira a pasta Wonder e use normalmente catálogo, autenticação e fluxos assíncronos para observar as séries correspondentes. Não há gerador de tráfego ou publicação automática de mensagens.

Para aplicar mudanças na coleta, reinicie Prometheus. JSONs são recarregados pelo provider. Recriar os contêineres preserva os volumes; não use `down -v`. `GRAFANA_ADMIN_PASSWORD` configura o administrador na primeira inicialização; alterá-la depois não redefine automaticamente a senha já persistida. Em uma instalação existente, altere a senha pelo perfil do usuário no Grafana e mantenha a configuração local alinhada. Esse comportamento é definido na [configuração oficial do Grafana](https://grafana.com/docs/grafana/latest/setup-grafana/configure-grafana/).

Para interromper somente a etapa 2: `docker compose stop grafana prometheus`. MailHog continua somente como ferramenta de teste de e-mail. Não foram adicionados alertas, logs, tracing, exporters ou métricas de negócio.

### Evidências da etapa 2 — 29/11/2026

- `openspec validate add-prometheus-grafana-dashboards --strict`, `promtool check config`, validação dos dois Composes e `git diff --check` passaram.
- Nove alvos UP, `pg_up=1`, MinIO autenticado e dez filas coletadas somente no job por objeto; o job agregado não contém `rabbitmq_queue_messages_ready`.
- As expressões PromQL dos quatro dashboards foram executadas contra o Prometheus real. As únicas famílias sem séries foram os timers dos listeners e publicações por fila, ainda sem uso nesta execução. Não foram publicadas mensagens nem enviados e-mails pela validação.
- Foram feitas consultas HTTP de leitura ao catálogo público e à configuração pública do realm, sem teste de carga. Os painéis de latência/erros sem tráfego não exibem valores artificiais.
- A API Grafana confirmou quatro dashboards provisionados na pasta Wonder, fonte Prometheus saudável, Visão geral como página inicial, links preservando tempo e recusa de acesso anônimo. Os quatro dashboards foram abertos em navegador headless com perfil temporário; não houve erro de carregamento. A Visão geral foi revisada visualmente para mostrar os nove alvos sem rolagem, priorizando core, notification e worker.
- Prometheus/Grafana foram recriados sem remover volumes. O histórico Prometheus anterior à recriação continuou consultável e o usuário Grafana conservou sua data original de criação.
- Foi criado somente o arquivo local ignorado `.secrets/grafana-admin-password`, com senha aleatória não impressa. `.env`, token MinIO e volumes de negócio foram preservados. Não houve alteração Java/Maven nesta etapa, por isso a suíte Java não foi repetida.
- A imagem Grafana 12.1.1 registra no startup uma tentativa duplicada de registro do plugin nativo `table`; as tabelas carregaram normalmente no navegador e o provisionamento foi concluído. Não foram instalados plugins adicionais.

### Ajuste solicitado: senha Grafana sem arquivo separado

A configuração passou a usar `GRAFANA_ADMIN_PASSWORD` no `.env` ou ambiente. Foram removidos o mount da senha e o entrypoint de verificação. O Compose exige valor não vazio. No ambiente local, a senha anterior foi migrada sem exposição para o `.env` ignorado, preservando o acesso ao volume existente, e o arquivo antigo foi removido.

Validação do ajuste: configuração dos dois Composes e OpenSpec válidos; login com a senha migrada preservado; quatro dashboards disponíveis; ausência do mount antigo; senha Grafana vazia na configuração das aplicações. O UID/GID 65534 do Prometheus foi confirmado na imagem fixada.

### Histórico anterior: token MinIO por variável (substituído pelo setup automático)

`MINIO_METRICS_TOKEN` substitui `MINIO_METRICS_TOKEN_FILE`. O script operacional atualiza o `.env` e o Prometheus renderiza sua configuração internamente. O mount e o arquivo separado de token foram removidos no ambiente local após validar a coleta autenticada. Não são necessários `chown`/`chmod` para token. A autenticação JWT do MinIO e os nove alvos permanecem preservados. As referências a arquivos de token nas evidências anteriores descrevem a configuração histórica.

Validação: geração real pelo mc salvou a variável sem exposição; nove alvos UP após recriar Prometheus; `promtool` aprovou `/tmp/prometheus.yml`; contêineres temporários recusaram token vazio e caracteres inválidos; os dois Composes e OpenSpec passaram; token vazio nas configurações das aplicações e ausência do mount antigo confirmados.


## Simplificação do setup — 30/11/2026

A change `simplify-production-observability-setup` removeu os dois scripts auxiliares e a geração de JWT. O SQL foi preservado e passou a executar no init nativo do PostgreSQL para volumes vazios; permanece disponível pelo comando manual desta documentação. Prometheus lê o YAML estático e MinIO expõe somente suas métricas sem JWT, com autenticação e permissões S3 preservadas.

Validação realizada em projeto Compose separado, com credenciais fictícias, portas dinâmicas no loopback e volumes exclusivos, no Docker Desktop 28.2.2. Foram usadas as imagens locais existentes das aplicações, sem alterações Java ou rebuild, e as mesmas versões de infraestrutura do Compose. O arquivo de teste foi derivado da configuração real; apenas isolamento, credenciais e referências às imagens das aplicações foram ajustados.

- Os dois Composes passaram em `config -q`; `promtool check config /etc/prometheus/prometheus.yml` aprovou o arquivo estático.
- O init em PostgreSQL 15 criou automaticamente a role dedicada com `pg_monitor` e `CONNECT`, sem superusuário, criação de bancos/roles ou replicação. O comando manual documentado passou duas vezes sobre o banco já inicializado.
- Usuário vazio, somente espaços, senha vazia e usuários `wonder` (administrador da fixture) e `postgres` foram recusados antes de modificar o administrador. A role e a senha do administrador permaneceram iguais.
- Nove alvos UP e `pg_up=1`; o endpoint MinIO respondeu com métricas reais sem autorização. Objeto privado de teste recusou acesso anônimo com 403; seu link assinado permitiu download. O cliente mc foi usado temporariamente apenas nessa validação, sem integrar o setup.
- A API Grafana confirmou os quatro dashboards, painéis e consultas iguais aos JSONs versionados, fonte Prometheus saudável e recusa de acesso anônimo com 401.
- PostgreSQL, Prometheus e Grafana foram recriados mantendo volumes. Dados de teste e OID da role foram preservados; os logs confirmaram que o init não foi reaplicado. Uma consulta dos nove alvos no instante anterior à recriação confirmou preservação do histórico Prometheus. Os quatro dashboards e o login Grafana continuaram disponíveis.
- A comparação com a versão anterior confirmou que o YAML de coleta mudou somente pela remoção das três linhas de autorização MinIO. Dashboards/provisioning, aplicações Java, imagens, filtros, portas do Compose real e arquivos de desenvolvimento não foram alterados. A suíte Java não foi repetida porque não houve alteração Java/Maven.

O `.env` local perdeu somente as duas variáveis obsoletas de métricas MinIO, sem exposição de seus valores. O ambiente de validação foi encerrado e seus volumes exclusivos removidos; volumes existentes de outros projetos foram preservados. A VPS não foi acessada nesta execução.
