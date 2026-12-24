# autostart-vbox.ps1 — يشغّل VirtualBox VM عند تسجيل الدخول (لويندوز 7/10/11 اللي بيستخدم VirtualBox).
# الاستخدام:
#   powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName "ERPNext"
#   powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName "ERPNext" -Remove
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$VMName,
    [switch]$Remove,
    [string]$VBoxManage = ""
)

$ErrorActionPreference = 'Stop'
$taskName = "ERPNext-VBox-$VMName"

if (-not $VBoxManage) {
    $candidates = @(
        "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe",
        "${env:ProgramFiles(x86)}\Oracle\VirtualBox\VBoxManage.exe"
    )
    $VBoxManage = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}

if ($Remove) {
    $t = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if (-not $t) { Write-Host "مفيش مهمة اسمها $taskName — مفيش حاجة تتشال."; exit 0 }
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "اتشالت المهمة: $taskName" -ForegroundColor Green
    exit 0
}

if (-not $VBoxManage -or -not (Test-Path $VBoxManage)) {
    Write-Host "مش لاقي VBoxManage.exe. حدده بالمسارات:" -ForegroundColor Red
    Write-Host '  -VBoxManage "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"'
    exit 1
}

$vms = & $VBoxManage list vms 2>$null
if ($vms -notmatch [regex]::Escape("`"$VMName`"")) {
    Write-Host "مفيش VM اسمها `"$VMName`". المتاح:" -ForegroundColor Red
    $vms
    exit 1
}

$action = New-ScheduledTaskAction -Execute $VBoxManage -Argument "startvm `"$VMName`" --type headless"
$trigger = New-ScheduledTaskTrigger -AtLogOn
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "اتعملت مهمة مجدولة: $taskName" -ForegroundColor Green
Write-Host "  هتشغّل الـVM `"$VMName`" headless أول ما تسجّل الدخول."
Write-Host "  للتجربة الآن:  Start-ScheduledTask -TaskName `"$taskName`""
Write-Host "  للإلغاء:       powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName `"$VMName`" -Remove"
