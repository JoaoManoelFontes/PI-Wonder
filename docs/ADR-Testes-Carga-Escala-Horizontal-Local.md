# ADR — Testes de carga e escala horizontal em ambiente local

| Registro | Informação |
| --- | --- |
| Data | 02/12/2026 |
| Situação | Decisão executada e validada |
| Escopo | Testes de carga do fluxo assíncrono de exportações |

## Contexto

O Wonder utiliza o RabbitMQ para distribuir solicitações de exportação entre instâncias do `worker`. Para avaliar o desempenho desse fluxo e validar o requisito de escalabilidade horizontal, o grupo precisa comparar o comportamento do sistema sob a mesma carga com diferentes quantidades de consumidores.

O ambiente local contém os componentes necessários para reproduzir o fluxo, gerar carga controlada e coletar métricas da API, das filas, das aplicações e dos contêineres.

## Decisão

Os testes serão executados localmente com Docker Compose e k6. Serão comparados três cenários, mantendo a mesma máquina, base de dados, carga, duração e configuração:

1. uma instância do `worker`;
2. duas instâncias do `worker`;
3. três instâncias do `worker`.

As réplicas serão iniciadas com o recurso de escala do Docker Compose. O RabbitMQ distribuirá as mensagens entre os consumidores ativos, permitindo comparar a capacidade de processamento com 1, 2 e 3 instâncias.

O cenário principal utilizará uma rota administrativa de exportação para percorrer o fluxo:

```text
k6 → Core → RabbitMQ → Worker → MinIO → Notification
```

O piloto progressivo definiu a carga oficial em 16 solicitações por segundo durante 30
segundos. Esse cenário fez o backlog crescer com um worker, sem falhas HTTP, DLQ ou
iterações descartadas. A tentativa de 32 solicitações por segundo saturou o Core e o
gerador antes de produzir uma comparação isolada dos workers, por isso foi mantida
somente como evidência do limite do ambiente.

## Ferramentas

| Ferramenta | Uso |
| --- | --- |
| k6 | Gerar a carga e medir latência, vazão e erros HTTP. |
| Docker Compose | Executar o ambiente e variar a quantidade de workers. |
| Prometheus e Grafana | Acompanhar aplicações, filas e infraestrutura. |
| cAdvisor | Medir CPU e memória dos contêineres. |
| RabbitMQ Management | Conferir profundidade da fila, consumidores e DLQs. |

## Resultados e evidências

Cada cenário foi repetido três vezes nas mesmas condições. Os resultados registraram:

- média e p95 do tempo de resposta da API;
- requisições aceitas por segundo e quantidade total de solicitações;
- taxa e tipos de erro;
- quantidade de consumidores ativos;
- profundidade máxima e evolução da fila durante a carga;
- tempo de drenagem após o fim da carga;
- mensagens encaminhadas para DLQ;
- consumo de CPU e memória de cada worker e do ambiente;
- arquivos gerados e conclusões publicadas pelo fluxo assíncrono;
- ganho percentual entre 1 e 2, 1 e 3, e 2 e 3 workers;
- gargalos identificados e comportamento observado ao aumentar as instâncias.

As nove medições oficiais aceitaram 4.328 solicitações sem falhas, descartes ou DLQ.
A mediana do tempo de drenagem caiu de 20 segundos com um worker para 14 segundos com
dois e 10 segundos com três. A mediana do backlog caiu de 52 para 35 e depois para 3
mensagens. O relatório completo está em [Relatório dos testes de carga e escala
horizontal](Relatorio-Testes-Carga.md).

O relatório preserva os resultados consolidados do k6, as evidências das filas, a
configuração da máquina, a quantidade de dados, o período e o commit de referência.

## Justificativa

O Docker Compose permite executar várias instâncias do `worker`, e o RabbitMQ distribui as mensagens entre os consumidores. A execução local preserva a arquitetura atual e permite observar, de maneira controlada e reproduzível, a resposta da API, o acúmulo de mensagens e a evolução da capacidade de processamento.

A comparação dos três cenários fornece as evidências necessárias para avaliar desempenho e escalabilidade horizontal, além de permitir identificar o ponto em que novas instâncias deixam de produzir ganho relevante.

## Condições da comparação

- As réplicas compartilharão os recursos do mesmo computador; os resultados serão interpretados dentro da configuração registrada para o ambiente local.
- Os três cenários utilizarão os mesmos dados, carga, duração e critérios de aceitação.
- A fila deverá estar no mesmo estado inicial antes de cada execução.
- Ganhos abaixo do esperado também serão resultados válidos e deverão indicar o gargalo observado.
- A máquina, as versões utilizadas, o commit testado, a quantidade de dados e os parâmetros do k6 deverão constar nas evidências.

## Próximos passos

1. validar a execução simultânea de três workers; concluído;
2. preparar dados reproduzíveis para a exportação; concluído;
3. criar e versionar o script k6; concluído;
4. executar o piloto e definir os critérios de aceitação; concluído;
5. realizar as medições com 1, 2 e 3 workers; concluído;
6. consolidar os gráficos, comparações e conclusões no relatório de testes; concluído.
