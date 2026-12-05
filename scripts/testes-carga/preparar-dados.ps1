$ErrorActionPreference = "Stop"

$raizProjeto = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$arquivoSql = Join-Path $PSScriptRoot "preparar-dados.sql"

Push-Location $raizProjeto
try {
    Get-Content -Raw $arquivoSql |
        docker compose exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'

    if ($LASTEXITCODE -ne 0) {
        throw "Não foi possível preparar a massa dos testes de carga."
    }
}
finally {
    Pop-Location
}
