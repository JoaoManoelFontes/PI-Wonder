# Relatório dos testes de carga e escala horizontal

## Objetivo

Avaliar o fluxo assíncrono de exportação de agendamentos e comparar seu comportamento
com uma, duas e três instâncias do `worker`, mantendo a mesma máquina, massa de dados,
carga e duração.

O fluxo exercitado foi:

```text
k6 → Core → RabbitMQ → Worker → MinIO → Notification
```

## Ambiente e ferramentas

| Item | Configuração |
| --- | --- |
| Execução | Docker Compose local |
| Máquina | 8 CPUs disponíveis para o Docker e 11,84 GiB de RAM física |
| Limite do Docker | 5,7 GiB |
| Massa | 7.300 agendamentos determinísticos de 2026 |
| Gerador | k6 2.4.0 em contêiner |
| Observabilidade | Prometheus, Grafana, cAdvisor e métricas do RabbitMQ |
| Período | 04 e 05/12/2026 |
| Referência do cenário | commit `3e7395f` |

Os resultados devem ser interpretados dentro do ambiente local. Todas as réplicas
compartilharam CPU, memória, banco, RabbitMQ, MinIO e rede do mesmo computador.

## Definição da carga

O piloto progressivo testou 1, 2, 4, 8, 16 e 32 solicitações por segundo. A carga
oficial foi definida em **16 solicitações por segundo durante 30 segundos**, com 32 VUs
iniciais e limite de 80.

Esse foi o maior cenário que executou todas as iterações, manteve 100% das solicitações
aceitas e produziu backlog mensurável sem DLQ. O cenário de 32 solicitações por segundo
foi mantido apenas como teste de limite porque descartou 291 iterações e saturou o Core
e o gerador antes de permitir uma comparação isolada dos workers.

## Resultados das medições oficiais

Cada quantidade de workers foi medida três vezes. A ordem foi alternada entre as
rodadas para reduzir o efeito do aquecimento e da ordem de execução.

| Workers | Rodada | Requisições | Falhas | Descartadas | Média HTTP | p95 HTTP | Máximo HTTP |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1 | 481 | 0 | 0 | 190,12 ms | 479,77 ms | 788,31 ms |
| 1 | 2 | 481 | 0 | 0 | 142,81 ms | 266,48 ms | 385,66 ms |
| 1 | 3 | 480 | 0 | 0 | 195,80 ms | 416,96 ms | 831,22 ms |
| 2 | 1 | 481 | 0 | 0 | 612,09 ms | 1.384,23 ms | 1.954,54 ms |
| 2 | 2 | 481 | 0 | 0 | 317,39 ms | 689,34 ms | 1.496,80 ms |
| 2 | 3 | 481 | 0 | 0 | 48,44 ms | 101,00 ms | 237,15 ms |
| 3 | 1 | 481 | 0 | 0 | 505,81 ms | 946,33 ms | 1.283,53 ms |
| 3 | 2 | 481 | 0 | 0 | 485,49 ms | 964,43 ms | 1.349,59 ms |
| 3 | 3 | 481 | 0 | 0 | 53,08 ms | 117,76 ms | 292,22 ms |

No total, as medições oficiais aceitaram **4.328 solicitações**, sem falha HTTP, sem
iteração descartada e sem mensagem em DLQ.

## Fila e processamento assíncrono

O backlog considera a soma de mensagens `ready` e `unacked`. Uma medição igual a zero
indica que a fila foi consumida entre os intervalos de coleta de 15 segundos do
Prometheus.

| Workers | Rodada | Pico de backlog | Drenagem após a carga | Distribuição entre workers |
| ---: | ---: | ---: | ---: | --- |
| 1 | 1 | 76 | 20 s | 481 |
| 1 | 2 | 12 | 9 s | 481 |
| 1 | 3 | 52 | 24 s | 480 |
| 2 | 1 | 81 | 19 s | 241 / 240 |
| 2 | 2 | 35 | 14 s | 240 / 241 |
| 2 | 3 | 0 | inferior ao intervalo de coleta | 241 / 240 |
| 3 | 1 | 22 | 10 s | 160 / 161 / 160 |
| 3 | 2 | 3 | 15 s | 161 / 160 / 160 |
| 3 | 3 | 1 | inferior ao intervalo de coleta | 161 / 160 / 160 |

### Consolidação por cenário

| Workers | Requisições | Mediana da média HTTP | Mediana do p95 | Mediana do backlog | Mediana da drenagem |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1.442 | 190,12 ms | 416,96 ms | 52 | 20 s |
| 2 | 1.443 | 317,39 ms | 689,34 ms | 35 | 14 s |
| 3 | 1.443 | 485,49 ms | 946,33 ms | 3 | 10 s |

Em relação a um worker, a mediana do backlog caiu aproximadamente **33%** com dois
workers e **94%** com três. A mediana do tempo de drenagem caiu **30%** com dois e
**50%** com três. A distribuição das mensagens foi equilibrada em todas as execuções
com múltiplos consumidores.

## Recursos observados

As amostras do Prometheus confirmaram que o ambiente permaneceu dentro do limite do
Docker. Os maiores valores observados durante as rodadas oficiais foram:

| Workers | Pico aproximado de CPU do Core | Pico aproximado de CPU dos workers | Memória máxima do Core | Memória total máxima dos workers |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1,14 CPU | 0,38 CPU | 972 MiB | 970 MiB |
| 2 | 1,37 CPU | 0,80 CPU | 973 MiB | 971 MiB |
| 3 | 1,29 CPU | 0,56 CPU | 986 MiB | 970 MiB |

Como os testes duraram 30 segundos e a coleta ocorre a cada 15 segundos, esses números
são amostras de pico, não perfis contínuos. O crescimento de memória de processos Java
também inclui aquecimento e retenção de heap entre as rodadas.

## Execução descartada

Uma execução com três workers iniciou somente 307 das 480 solicitações previstas e
descartou 173 iterações no gerador. O p95 chegou a 13,09 segundos. As 307 solicitações
recebidas foram processadas sem erro e distribuídas em 102, 103 e 102 mensagens, sem
DLQ, mas a rodada foi excluída da comparação oficial porque não aplicou a mesma carga.

A repetição feita após estabilizar o ambiente executou 481 solicitações, sem descartes,
com p95 de 117,76 ms e distribuição 161/160/160. Isso caracteriza a ocorrência como
variação e limitação do ambiente local, não falha funcional do fluxo assíncrono.

## Interpretação

O tempo HTTP mede a aceitação da solicitação pelo Core, não a conclusão do arquivo.
Por isso, o aumento de workers não precisa reduzir a latência da API. Nas medições, o
p95 HTTP variou e chegou a aumentar quando mais processos competiram pelos mesmos
recursos locais.

Os indicadores adequados para avaliar a escala horizontal foram profundidade da fila,
tempo de drenagem e distribuição do processamento. Neles, três workers apresentaram o
melhor comportamento consolidado: menor backlog, menor tempo mediano de drenagem e
divisão praticamente uniforme das mensagens.

Dois workers não melhoraram todas as rodadas isoladamente. Esse resultado é coerente
com a execução em uma única máquina, onde as réplicas compartilham recursos. Mesmo
assim, a comparação mostrou que o RabbitMQ distribui corretamente o trabalho e que o
sistema utiliza as réplicas adicionais sem duplicar ou perder exportações.

## Conclusão

O teste validou o fluxo de exportações sob carga e demonstrou escalabilidade horizontal
do processamento assíncrono no ambiente local. Todos os cenários oficiais tiveram 100%
de aceitação, nenhuma DLQ e processamento completo. A inclusão de consumidores reduziu
a pressão consolidada da fila, e três workers reduziram pela metade a mediana do tempo
de drenagem em comparação com um worker.

O ganho não é linear porque Core, PostgreSQL, RabbitMQ, MinIO e workers compartilham a
mesma máquina. Para uma avaliação de capacidade de produção, seria necessário repetir
o teste em infraestrutura dedicada, mas isso não impede a validação da distribuição e
da escala horizontal prevista na arquitetura atual.

## Reprodução

A preparação da massa e a execução estão documentadas em
`scripts/testes-carga/README.md`. Os parâmetros oficiais são:

```powershell
.\scripts\testes-carga\executar-k6.ps1 `
  -Taxa 16 `
  -Duracao 30s `
  -VusIniciais 32 `
  -VusMaximos 80 `
  -Cenario medicao-N-workers
```

Os parâmetros, critérios e resultados consolidados estão registrados neste relatório.
O executor recebe o token administrativo somente durante a execução e não persiste
credenciais ou outros dados de autenticação no repositório.
