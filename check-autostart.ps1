# check-autostart.ps1 — فحص التشغيل التلقائي من ناحية ويندوز (WSL + VirtualBox).
# بيقولك: ملف Startup موجود؟ الخدمات enabled/active جوه أوبونتو؟ المنفذ 8000 بيرد؟
[CmdletBinding()]
param(
    [string]$Distro = "",
    [int]$Port = 8000
)

$ErrorActionPreference = 'Continue'
function Say($t) { Write-Host "`n==> $t" -ForegroundColor Cyan }
function Ok($t)  { Write-Host "  [OK]   $t" -ForegroundColor Green }
function Bad($t) { Write-Host "  [FAIL] $t" -ForegroundColor Red; $script:missing++ }
function Fix($t) { Write-Host "         الحل: $t" -ForegroundColor Yellow }
$script:missing = 0

Say "1) ملف التشغيل التلقائي في Startup (WSL)"
$startups = @(
    [Environment]::GetFolderPath('Startup'),
    (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Startup')
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
$found = $false
foreach ($d in $startups) {
    Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -like 'start-erpnext*') { Ok "موجود: $($_.FullName)"; $found = $true }
    }
}
if (-not $found) {
    Bad "ملف start-erpnext-on-logon.vbs مش موجود في Startup"
    Fix "من أوبونتو: bash ~/enable-autostart.sh — أو انسخ install\start-erpnext-on-logon.vbs لمجلد shell:startup"
}

Say "2) الخدمات جوه أوبونتو"
if (-not $Distro) {
    $Distro = (wsl.exe -l -q 2>$null | Select-Object -First 1)
    if ($Distro) { $Distro = $Distro.Trim() }
}
if (-not $Distro) {
    Bad "مش لاقي توزيعة WSL"
    Fix "wsl -l -v — ولو مفيش توزيعة، التثبيت لسه ما اتعملش"
} else {
    Ok "التوزيعة: $Distro"
    $state = & wsl.exe -d $Distro -u root -- systemctl is-system-running 2>$null
    if ("$state".Trim() -match 'running|degraded') { Ok "systemd شغال ($($state.Trim()))" }
    else { Bad "systemd مش شغال جوه $Distro"; Fix "اتأكد إن /etc/wsl.conf فيه systemd=true وبعدها: wsl --shutdown" }

    foreach ($s in @('erpnext', 'erpnext-redis', 'erpnext-worker', 'erpnext-scheduler')) {
        $en = & wsl.exe -d $Distro -u root -- systemctl is-enabled $s 2>$null
        $ac = & wsl.exe -d $Distro -u root -- systemctl is-active $s 2>$null
        if ("$en".Trim() -eq 'enabled') { Ok "$s: enabled" } else { Bad "$s: مش enabled"; Fix "sudo systemctl enable $s (جوه أوبونتو)" }
        if ("$ac".Trim() -eq 'active')  { Ok "$s: active" }  else { Bad "$s: مش active";  Fix "sudo systemctl restart $s ثم: sudo journalctl -u $s -n 30" }
    }
}

Say "3) السايت على المنفذ $Port"
try {
    $r = Invoke-WebRequest -Uri "http://localhost:$Port" -UseBasicParsing -TimeoutSec 15
    if ($r.StatusCode -eq 200) { Ok "http://localhost:$Port بيرد 200" } else { Bad "بيرد $($r.StatusCode)"; Fix "bash ~/doctor.sh (جوه أوبونتو)" }
} catch {
    Bad "مش بيرد على http://localhost:$Port"
    Fix "bash ~/doctor.sh (جوه أوبونتو)"
}

Say "4) تشغيل تلقائي لـ VirtualBox (ويندوز 7)"
$vt = Get-ScheduledTask -TaskName 'ERPNext-VBox-*' -ErrorAction SilentlyContinue
if ($vt) { $vt | ForEach-Object { Ok "مهمة مجدولة موجودة: $($_.TaskName)" } }
else { Write-Host "  [--]   مفيش مهمة VirtualBox (طبيعي لو مش بتستخدم VirtualBox)" -ForegroundColor DarkGray }

Say "الخلاصة"
if ($script:missing -eq 0) { Write-Host "  كله تمام: الجهاز هيفتح ERPNext لوحده." -ForegroundColor Green }
else { Write-Host "  فيه $($script:missing) بند محتاج إصلاح — الحلول مكتوبة فوق." -ForegroundColor Yellow }
