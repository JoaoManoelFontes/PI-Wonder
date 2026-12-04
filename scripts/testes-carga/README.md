# Massa dos testes de carga

Esta etapa prepara uma base fixa para comparar o processamento com 1, 2 e 3 workers.
Os dados são exclusivos dos testes, não dependem de usuários reais do Keycloak e não
fazem parte das migrations da aplicação.

A massa contém 7.300 agendamentos entre 01/01/2026 e 31/12/2026, com 20 registros por
dia e distribuição determinística entre `PENDENTE`, `CONFIRMADO`, `CANCELADO` e
`CONCLUIDO`.

Com o PostgreSQL do Compose em execução, prepare ou recrie os dados:

```powershell
.\scripts\testes-carga\preparar-dados.ps1
```

O comando pode ser repetido: antes da inserção ele remove somente os agendamentos
identificados pela massa de carga. Ao final, imprime a quantidade por status e o período.

Para remover todos os registros exclusivos desta etapa:

```powershell
.\scripts\testes-carga\limpar-dados.ps1
```

O período de referência para a exportação será:

```text
data_inicio=2026-01-01&data_fim=2026-12-31
```
