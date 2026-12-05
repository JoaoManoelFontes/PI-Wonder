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

## Gerador de carga

O cenário `exportacoes.js` usa `constant-arrival-rate` para solicitar exportações de
agendamentos em uma taxa controlada. A carga final será definida somente depois do
piloto; os valores padrão desta etapa são 1 solicitação por segundo durante 30 segundos.

O k6 é executado pela imagem oficial `grafana/k6:2.4.0`, sem instalação global. Antes
de executar, copie um access token recente de uma sessão administrativa autenticada.
No navegador, o token pode ser consultado no cabeçalho `Authorization` de uma requisição
à API pela aba Rede das ferramentas de desenvolvimento. Não salve o token em arquivo.

Execute o cenário padrão. O comando solicitará o cabeçalho `Authorization` completo
de forma protegida, sem exibi-lo no terminal:

```powershell
.\scripts\testes-carga\executar-k6.ps1
```

Antes do piloto, valide o fluxo com exatamente uma solicitação:

```powershell
.\scripts\testes-carga\executar-k6.ps1 -Smoke
```

Quando solicitado, cole o token integralmente. O script aceita tanto o JWT puro quanto
o cabeçalho iniciado por `Bearer`. Não use marcadores `< >` nem valores abreviados com
reticências. O modo `-Smoke` usa uma única iteração e não depende da duração ou da
quantidade de VUs do cenário de carga. Antes de iniciar, o comando também confere a
expiração do JWT e exige validade suficiente para a duração do cenário mais um minuto.

Os parâmetros permitem variar o piloto sem editar o JavaScript:

```powershell
.\scripts\testes-carga\executar-k6.ps1 `
  -Taxa 2 `
  -Duracao 1m `
  -VusIniciais 4 `
  -VusMaximos 40 `
  -Cenario piloto-02
```

O script mede duração das solicitações, taxa de sucesso, checks, requisições aceitas e
falhas. Cada execução salva o resumo JSON em `scripts/testes-carga/resultados`. Use um
token novo antes de cada medição para evitar que a expiração interfira no resultado.

## Carga oficial definida pelo piloto

O piloto progressivo definiu a carga de comparação em 16 solicitações por segundo
durante 30 segundos. Esse foi o maior cenário sem falhas ou iterações descartadas que
produziu backlog mensurável com um worker.

```powershell
.\scripts\testes-carga\executar-k6.ps1 `
  -Taxa 16 `
  -Duracao 30s `
  -VusIniciais 32 `
  -VusMaximos 80 `
  -Cenario medicao-1-worker
```

Os resultados e a justificativa estão em `docs/Testes-Carga-Piloto.md`.
