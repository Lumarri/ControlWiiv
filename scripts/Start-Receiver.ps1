$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$bundledReceiver = Join-Path $projectRoot 'ControlWiiv-Receptor.exe'
if (-not (Test-Path -LiteralPath $bundledReceiver)) {
    $bundledReceiver = Join-Path $projectRoot 'dist\ControlWiiv-Receptor.exe'
}
if (Test-Path -LiteralPath $bundledReceiver) {
    Start-Process -FilePath $bundledReceiver -WorkingDirectory $projectRoot -WindowStyle Hidden
    exit 0
}
$pythonCommand = Get-Command python.exe -ErrorAction SilentlyContinue
if (-not $pythonCommand) {
    Write-Host 'Instala Python 3.10 o superior (con Tcl/Tk) y activa Add Python to PATH.' -ForegroundColor Yellow
    Write-Host 'Luego vuelve a abrir Iniciar-Receptor.cmd.'
    exit 1
}
$pythonPath = $pythonCommand.Source
& $pythonPath -c 'import sys, tkinter; assert sys.version_info >= (3, 10)'
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Se necesita Python 3.10 o superior con Tcl/Tk.' -ForegroundColor Yellow
    exit 1
}
$receiverScript = Join-Path $projectRoot 'receiver\server.py'
Start-Process -FilePath $pythonPath -ArgumentList @('"' + $receiverScript + '"') -WorkingDirectory $projectRoot -WindowStyle Hidden
