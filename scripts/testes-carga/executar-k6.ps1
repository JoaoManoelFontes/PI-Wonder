param(
    [string]$Token,

    [ValidateRange(1, 1000)]
    [int]$Taxa = 1,

    [ValidatePattern('^\d+[smh]$')]
    [string]$Duracao = '30s',

    [ValidateRange(1, 1000)]
    [int]$VusIniciais = 2,

    [ValidateRange(1, 5000)]
    [int]$VusMaximos = 20,

    [ValidatePattern('^\d{4}-\d{2}-\d{2}$')]
    [string]$DataInicio = '2026-01-01',

    [ValidatePattern('^\d{4}-\d{2}-\d{2}$')]
    [string]$DataFim = '2026-12-31',

    [ValidatePattern('^[a-z0-9][a-z0-9-]*$')]
    [string]$Cenario = 'piloto',

    [string]$BaseUrl = 'http://host.docker.internal:8080',

    [switch]$Smoke
)

$ErrorActionPreference = 'Stop'

if ($VusMaximos -lt $VusIniciais) {
    throw 'VusMaximos não pode ser menor que VusIniciais.'
}
if ($DataInicio -gt $DataFim) {
    throw 'DataInicio não pode ser posterior a DataFim.'
}

if ([string]::IsNullOrWhiteSpace($Token)) {
    $tokenSeguro = Read-Host 'Cole o cabecalho Authorization completo' -AsSecureString
    $ponteiroToken = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($tokenSeguro)
    try {
        $Token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ponteiroToken)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ponteiroToken)
    }
}

$Token = $Token.Trim()
if ($Token.StartsWith('Bearer ', [System.StringComparison]::OrdinalIgnoreCase)) {
    $Token = $Token.Substring(7).Trim()
}
if ($Token.StartsWith('<') -or $Token.EndsWith('>') -or $Token.Contains('…') -or $Token.Contains('...')) {
    throw 'Informe o token completo, sem < > e sem reticencias.'
}
if ($Token -notmatch '^[^.\s]+\.[^.\s]+\.[^.\s]+$') {
    throw 'O valor informado nao possui o formato de um JWT completo.'
}

try {
    $partePayload = $Token.Split('.')[1].Replace('-', '+').Replace('_', '/')
    while ($partePayload.Length % 4 -ne 0) { $partePayload += '=' }
    $jsonPayload = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($partePayload))
}
catch {
    throw 'O token nao esta completo ou foi copiado com caracteres invalidos. Copie o valor completo do cabecalho Authorization.'
}

try {
    $payload = $jsonPayload | ConvertFrom-Json
}
catch {
    throw 'O conteudo do token nao e um JWT valido. Entre novamente e copie o valor completo da requisicao mais recente.'
}

if ($null -eq $payload.exp -or -not [long]::TryParse([string]$payload.exp, [ref]$null)) {
    throw 'O token nao informa uma expiracao valida.'
}
$expiraEm = [DateTimeOffset]::FromUnixTimeSeconds([long]$payload.exp)

$segundosDuracao = if ($Smoke) {
    0
}
else {
    $valorDuracao = [int]$Duracao.Substring(0, $Duracao.Length - 1)
    switch ($Duracao[-1]) {
        's' { $valorDuracao }
        'm' { $valorDuracao * 60 }
        'h' { $valorDuracao * 3600 }
    }
}
$validadeMinima = [DateTimeOffset]::UtcNow.AddSeconds($segundosDuracao + 60)
if ($expiraEm -le $validadeMinima) {
    $horarioLocal = $expiraEm.ToLocalTime().ToString('dd/MM/yyyy HH:mm:ss')
    throw "O token expira em $horarioLocal. Entre novamente e copie o token da requisicao mais recente."
}

$imagemK6 = 'grafana/k6:2.4.0'
$diretorioScript = Resolve-Path $PSScriptRoot
$diretorioResultados = Join-Path $PSScriptRoot 'resultados'
New-Item -ItemType Directory -Force -Path $diretorioResultados | Out-Null

$instante = Get-Date -Format 'yyyyMMdd-HHmmss'
$nomeCenario = if ($Smoke -and -not $PSBoundParameters.ContainsKey('Cenario')) { 'smoke-etapa3' } else { $Cenario }
$arquivoResultado = "/scripts/resultados/$nomeCenario-$instante.json"
$tokenAnterior = $env:K6_ACCESS_TOKEN

try {
    $env:K6_ACCESS_TOKEN = $Token
    docker run --rm `
        -e K6_ACCESS_TOKEN `
        -e "K6_BASE_URL=$BaseUrl" `
        -e "K6_TAXA=$Taxa" `
        -e "K6_DURACAO=$Duracao" `
        -e "K6_VUS_INICIAIS=$VusIniciais" `
        -e "K6_VUS_MAXIMOS=$VusMaximos" `
        -e "K6_DATA_INICIO=$DataInicio" `
        -e "K6_DATA_FIM=$DataFim" `
        -e "K6_MODO=$(if ($Smoke) { 'smoke' } else { 'carga' })" `
        -v "${diretorioScript}:/scripts" `
        $imagemK6 run --summary-export $arquivoResultado /scripts/exportacoes.js

    if ($LASTEXITCODE -ne 0) {
        throw "O k6 encerrou com codigo $LASTEXITCODE."
    }
}
finally {
    if ($null -eq $tokenAnterior) {
        Remove-Item Env:K6_ACCESS_TOKEN -ErrorAction SilentlyContinue
    }
    else {
        $env:K6_ACCESS_TOKEN = $tokenAnterior
    }
}

Write-Output "Resumo salvo em scripts/testes-carga/resultados/$nomeCenario-$instante.json"
