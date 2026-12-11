# Only needed if Windows Firewall blocks the phone on its hotspot network.
$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Ejecuta Permitir-Hotspot.cmd como administrador para permitir el puerto local del mando.' -ForegroundColor Yellow
    exit 1
}
$ruleName = 'ControlWiiv-Phone-Local'
if (-not (Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $ruleName -DisplayName 'ControlWiiv - celular en red local' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 26761 -RemoteAddress LocalSubnet -Profile Any | Out-Null
}
Write-Host 'Puerto TCP 26761 permitido solamente desde la subred local.' -ForegroundColor Green
Write-Host 'Para quitar la regla: Remove-NetFirewallRule -Name ControlWiiv-Phone-Local'
