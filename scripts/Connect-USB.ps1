param([string]$DeviceId)
$ErrorActionPreference = 'Stop'
$adbCommand = Get-Command adb.exe -ErrorAction SilentlyContinue
$adbPath = if ($adbCommand) { $adbCommand.Source } else { $null }
if (-not $adbPath) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe')
    )
    if ($env:ANDROID_HOME) { $candidates += Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe' }
    if ($env:ANDROID_SDK_ROOT) { $candidates += Join-Path $env:ANDROID_SDK_ROOT 'platform-tools\adb.exe' }
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { $adbPath = $candidate; break }
    }
}
if (-not $adbPath) {
    Write-Host 'No se encontro adb.exe. Instala Android SDK Platform Tools y agrega su carpeta al PATH.' -ForegroundColor Yellow
    Write-Host 'https://developer.android.com/tools/releases/platform-tools'
    exit 1
}
$deviceLines = @(& $adbPath devices)
$authorizedDevices = @($deviceLines | Select-String -Pattern '^([^\s]+)\s+device$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
if ($DeviceId) {
    if ($DeviceId -notin $authorizedDevices) { throw 'El dispositivo indicado no esta conectado o autorizado.' }
} elseif ($authorizedDevices.Count -eq 1) {
    $DeviceId = $authorizedDevices[0]
} elseif ($authorizedDevices.Count -eq 0) {
    Write-Host 'Conecta el celular con un cable de datos, activa Depuracion USB y acepta la autorizacion en el celular.' -ForegroundColor Yellow
    $deviceLines | Write-Host
    exit 1
} else {
    Write-Host 'Hay varios dispositivos. Ejecuta scripts\Connect-USB.ps1 -DeviceId SERIAL.' -ForegroundColor Yellow
    $deviceLines | Write-Host
    exit 1
}
& $adbPath -s $DeviceId reverse tcp:26761 tcp:26761
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el enlace USB.' }
Write-Host 'USB listo. Abre Iniciar-Receptor.cmd, elige Cable USB en la app e introduce el PIN.' -ForegroundColor Green
Write-Host 'No necesitas activar anclaje USB. Repite este paso si desconectas el cable o reinicias el celular.'
