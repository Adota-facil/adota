param(
    [Parameter(Mandatory = $true)]
    [string]$ApiUrl
)

$ErrorActionPreference = 'Stop'
$endereco = $null
if (-not [Uri]::TryCreate($ApiUrl, [UriKind]::Absolute, [ref]$endereco) -or
    $endereco.Scheme -ne 'https' -or $endereco.IsLoopback -or
    $endereco.UserInfo -or $endereco.Query -or $endereco.Fragment -or
    $endereco.AbsolutePath -ne '/') {
    throw 'Informe a origem HTTPS da API de homologação, sem caminho, credenciais ou parâmetros.'
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
    $flutter = Get-Command flutter -ErrorAction Stop
    foreach ($arquivo in @('android/app/google-services.json', 'android/app/src/debug/google-services.json')) {
        if (-not (Test-Path -LiteralPath $arquivo -PathType Leaf)) {
            if ($arquivo -eq 'android/app/google-services.json') {
                throw 'A configuração Android do Firebase está ausente.'
            }
            continue
        }
        $firebase = Get-Content -LiteralPath $arquivo -Raw | ConvertFrom-Json
        if ($firebase.project_info.project_id -ne 'adota-facil-8c2b9') {
            throw "O arquivo $arquivo deve apontar para o projeto Firebase do Adota Fácil."
        }
    }
    $origem = $endereco.GetLeftPart([UriPartial]::Authority)
    try {
        $saude = Invoke-RestMethod -Uri "$origem/health" -Method Get -TimeoutSec 120
        if ($saude.status -ne 'ok') {
            throw 'Resposta de saúde inesperada.'
        }
        $animais = Invoke-RestMethod -Uri "$origem/animais" -Method Get -TimeoutSec 90
        if ($null -eq $animais -or $null -eq $animais.PSObject.Properties['itens'] -or
            $animais.itens -isnot [System.Array]) {
            throw 'Resposta da listagem de animais inválida.'
        }
    } catch {
        throw 'API de homologação indisponível ou sem acesso à listagem do Firebase. Verifique o deploy, as credenciais e os logs antes de gerar o APK.'
    }
    & $flutter.Source build apk --debug '--dart-define=ADOTA_API_PYTHON=true' "--dart-define=ADOTA_API_URL=$origem"
    if ($LASTEXITCODE -ne 0) {
        throw "O Flutter não gerou o APK. Código de saída: $LASTEXITCODE."
    }
    Get-Item -LiteralPath 'build/app/outputs/flutter-apk/app-debug.apk'
} finally {
    Pop-Location
}
