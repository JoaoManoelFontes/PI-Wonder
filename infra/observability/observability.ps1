param(
    [Parameter(Mandatory)]
    [ValidateSet('PrepararBanco', 'GerarToken')]
    [string] $Acao
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$raiz = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Push-Location $raiz

$imagemMc = 'bitnamilegacy/minio-client:2025.7.21'

function Confirmar-Sucesso([string] $mensagem) {
    if ($LASTEXITCODE -ne 0) { throw $mensagem }
}


try {
    # O JSON contém segredos: mantê-lo somente em memória, sem imprimir a configuração.
    $json = & docker compose config --format json
    Confirmar-Sucesso 'Configuração inválida. Preencha o .env conforme a documentação.'
    $configuracao = ($json -join "`n") | ConvertFrom-Json
    $rede = $configuracao.networks.default.name

    switch ($Acao) {
        'PrepararBanco' {
            $usuario = $configuracao.services.'postgres-exporter'.environment.DATA_SOURCE_USER
            $senha = $configuracao.services.'postgres-exporter'.environment.DATA_SOURCE_PASS
            if ($usuario -eq $configuracao.services.postgres.environment.POSTGRES_USER -or $usuario -eq 'postgres') {
                throw 'O usuário de métricas deve ser dedicado; não use o administrador do banco.'
            }
            $usuarioAnterior = $env:POSTGRES_METRICS_USER
            $senhaAnterior = $env:POSTGRES_METRICS_PASSWORD
            try {
                $env:POSTGRES_METRICS_USER = $usuario
                $env:POSTGRES_METRICS_PASSWORD = $senha
                Get-Content -Raw (Join-Path $PSScriptRoot 'postgres-metrics.sql') |
                    & docker compose exec -T -e POSTGRES_METRICS_USER -e POSTGRES_METRICS_PASSWORD postgres `
                        sh -ec 'exec psql -X -q -U "$POSTGRES_USER" -d "$POSTGRES_DB"' > $null
                Confirmar-Sucesso 'Falha no provisionamento do usuário de monitoramento.'
            } finally {
                $env:POSTGRES_METRICS_USER = $usuarioAnterior
                $env:POSTGRES_METRICS_PASSWORD = $senhaAnterior
            }
            Write-Output 'Usuário de monitoramento provisionado; dados existentes preservados.'
        }
        'GerarToken' {
            $aliasAnterior = $env:MC_HOST_metrics
            try {
                $usuario = [Uri]::EscapeDataString($configuracao.services.minio.environment.MINIO_ROOT_USER)
                $senha = [Uri]::EscapeDataString($configuracao.services.minio.environment.MINIO_ROOT_PASSWORD)
                $env:MC_HOST_metrics = "http://${usuario}:${senha}@minio:9000"
                $resultado = & docker run --rm --network $rede --env MC_HOST_metrics `
                    --entrypoint /opt/bitnami/minio-client/bin/mc $imagemMc `
                    --json --no-color admin prometheus generate metrics cluster --api-version v2 2>$null
                Confirmar-Sucesso 'Falha ao gerar o token MinIO. Confira o serviço e as credenciais locais.'
                $token = (($resultado -join "`n") | ConvertFrom-Json).bearerToken
                if ([string]::IsNullOrWhiteSpace($token)) { throw 'O cliente mc não retornou um token.' }
                if ($token -notmatch '^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$') { throw 'O cliente mc retornou um JWT em formato inesperado.' }
                $arquivoAmbiente = Join-Path $raiz '.env'
                $textoAmbiente = [IO.File]::ReadAllText($arquivoAmbiente)
                $textoAmbiente = [regex]::Replace($textoAmbiente, '(?m)^MINIO_METRICS_TOKEN_FILE=.*\r?\n?', '')
                $textoAmbiente = [regex]::Replace($textoAmbiente, '(?m)^MINIO_METRICS_TOKEN=.*\r?\n?', '')
                $textoAmbiente = $textoAmbiente.TrimEnd() + "`nMINIO_METRICS_TOKEN=" + $token + "`n"
                [IO.File]::WriteAllText($arquivoAmbiente, $textoAmbiente, [Text.UTF8Encoding]::new($false))
                Write-Output 'MINIO_METRICS_TOKEN atualizado no .env local, sem exibir o valor. Recrie Prometheus para aplicar.'
            } finally { $env:MC_HOST_metrics = $aliasAnterior }
        }
    }
} finally { Pop-Location }
