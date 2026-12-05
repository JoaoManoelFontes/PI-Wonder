# Piloto dos testes de carga

## Ambiente

O piloto foi executado em 04/12/2026 no ambiente local com Docker Desktop, 8 CPUs
disponíveis para o Docker, limite de 5,7 GiB e um computador com 11,84 GiB de memória.
Foi utilizado um worker e a massa fixa de 7.300 agendamentos de 2026. Prometheus,
Grafana, cAdvisor e os exporters permaneceram ativos durante todas as execuções.

Commit de referência: `3e7395f`.

## Progressão da carga

Todos os cenários duraram 30 segundos e utilizaram a mesma rota, dados e ambiente.

| Taxa | Requisições | Falhas | Descartadas | Média | p95 | Pico ready | Pico unacked |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1/s | 30 | 0 | 0 | 138 ms | 263 ms | 0 | 1 |
| 2/s | 61 | 0 | 0 | 102 ms | 141 ms | 0 | 1 |
| 4/s | 121 | 0 | 0 | 92 ms | 137 ms | 0 | 0 |
| 8/s | 241 | 0 | 0 | 91 ms | 149 ms | 0 | 0 |
| 16/s | 481 | 0 | 0 | 904 ms | 1,81 s | 0 | 163 |
| 32/s | 670 | 0 | 291 | 7,45 s | 13,40 s | 25 | 250 |

Em 16/s, o backlog foi totalmente drenado cerca de 25 segundos depois da carga e não
houve mensagens em DLQ. Em 32/s, o Core chegou a aproximadamente 1,96 CPU e 1.036 MiB,
o p95 ultrapassou 13 segundos e o k6 atingiu o limite de 200 VUs. Embora as 670
requisições executadas tenham sido aceitas, 291 iterações previstas não puderam ser
iniciadas. O backlog drenou sem DLQ após o teste.

O valor `unacked` faz parte do backlog: o RabbitMQ entrega mensagens antecipadamente ao
consumidor, mas elas permanecem pendentes até o worker concluir e confirmar o
processamento. Por isso, a comparação considerará `ready + unacked`, e não apenas
`ready`.

## Decisão

A carga oficial será de **16 solicitações por segundo durante 30 segundos**, com 32 VUs
iniciais e limite de 80. Foi o maior cenário que, simultaneamente:

- executou todas as iterações previstas;
- manteve 100% das solicitações aceitas;
- não produziu DLQ;
- criou backlog mensurável com um worker;
- preservou margem para comparar 1, 2 e 3 workers.

O cenário de 32/s foi classificado como teste de limite do ambiente, não como carga de
comparação, porque o Core e o gerador se tornaram gargalos antes de uma análise isolada
da escala dos workers.

## Critérios das medições oficiais

Cada cenário com 1, 2 e 3 workers utilizou os mesmos parâmetros e começou com as filas
de geração e DLQs vazias. Foram registrados:

- taxa de sucesso da API de pelo menos 99% e nenhuma iteração descartada;
- média, p95 e máximo da resposta HTTP;
- pico de `ready`, `unacked` e soma do backlog;
- tempo de drenagem depois do término da carga;
- mensagens em DLQ;
- CPU e memória do Core, workers, RabbitMQ e PostgreSQL;
- quantidade de consumidores e arquivos concluídos.

As medições oficiais foram concluídas e estão consolidadas em
[Relatório dos testes de carga e escala horizontal](Relatorio-Testes-Carga.md).
