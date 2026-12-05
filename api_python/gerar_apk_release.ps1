param(
    [string]$ApiUrl = 'https://adota-facil-api-homologacao.onrender.com'
)

$ErrorActionPreference = 'Stop'
$uri = [Uri]$ApiUrl
if ($uri.Scheme -ne 'https' -or $uri.IsLoopback -or $uri.UserInfo -or
    $uri.Query -or $uri.Fragment -or $uri.AbsolutePath -ne '/') {
    throw 'Informe somente a origem HTTPS aprovada da API.'
}
$origem = $uri.GetLeftPart([UriPartial]::Authority)
foreach ($nome in @('ADOTA_ANDROID_KEYSTORE', 'ADOTA_ANDROID_STORE_PASSWORD', 'ADOTA_ANDROID_KEY_ALIAS', 'ADOTA_ANDROID_KEY_PASSWORD')) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($nome))) {
        throw "Configure $nome no ambiente local protegido."
    }
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
    $raiz = (Get-Location).Path
    $chave = (Resolve-Path -LiteralPath $env:ADOTA_ANDROID_KEYSTORE).Path
    if ($chave.StartsWith($raiz + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'A chave de assinatura precisa estar fora do repositório.'
    }
    $env:ADOTA_ANDROID_KEYSTORE = $chave
    $firebase = Get-Content -LiteralPath 'android/app/google-services.json' -Raw | ConvertFrom-Json
    if ($firebase.project_info.project_id -ne 'adota-facil-8c2b9') {
        throw 'Projeto Firebase incorreto.'
    }
    if ((Invoke-RestMethod "$origem/health" -TimeoutSec 120).status -ne 'ok') {
        throw 'API indisponível.'
    }
    $catalogo = Invoke-RestMethod "$origem/animais" -TimeoutSec 90
    if ($catalogo.itens -isnot [System.Array]) {
        throw 'Catálogo indisponível.'
    }
    $sdk = $env:ANDROID_HOME
    if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
    if (-not $sdk) { throw 'Configure ANDROID_HOME ou ANDROID_SDK_ROOT.' }
    $assinador = Get-ChildItem -Path (Join-Path $sdk 'build-tools') -Filter 'apksigner.bat' -Recurse |
        Sort-Object FullName -Descending | Select-Object -First 1
    if (-not $assinador) { throw 'apksigner não encontrado.' }
    flutter build apk --release '--dart-define=ADOTA_API_PYTHON=true' "--dart-define=ADOTA_API_URL=$origem"
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar APK release.' }
    $apk = 'build/app/outputs/flutter-apk/app-release.apk'
    & $assinador.FullName verify --verbose --print-certs $apk
    if ($LASTEXITCODE -ne 0) { throw 'Assinatura inválida. Não distribua o APK.' }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $apk).Hash.ToLowerInvariant()
    Set-Content -LiteralPath "$apk.sha256" -Encoding ascii -Value "$hash  app-release.apk"
    Get-Item -LiteralPath $apk
} finally {
    Pop-Location
}
