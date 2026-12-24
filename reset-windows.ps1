# reset-windows.ps1 — يشيل أي تشغيل تلقائي على ويندوز اتعمل لإعداد ERPNext (WSL / Ubuntu / VirtualBox).
# بيطبع اللي هيتحذف الأول، وبيطلب تأكيد، وبيمسح أسماء مطابقة بس. idempotent.
[CmdletBinding()]
param([switch]$Yes)

$ErrorActionPreference = 'Continue'
$patterns = @('erpnext', 'start-erpnext', 'virtualbox', 'vbox', 'ubuntu')

function Test-Match([string]$name) {
    if ([string]::IsNullOrWhiteSpace($name)) { return $false }
    foreach ($p in $patterns) { if ($name.ToLower().Contains($p)) { return $true } }
    return $false
}

Write-Host "`n==> الملخص: ده اللي هيتحذف" -ForegroundColor Cyan
$plan = New-Object System.Collections.ArrayList

# 1) مجلدات Startup (المستخدم الحالي + كل المستخدمين)
$startupDirs = @(
    [Environment]::GetFolderPath('Startup'),
    (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Startup')
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique

foreach ($dir in $startupDirs) {
    Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
        if (Test-Match $_.Name) {
            [void]$plan.Add([pscustomobject]@{ Kind = 'Startup'; Path = $_.FullName; Name = $null; Key = $null })
        }
    }
}

# 2) مهام مجدولة (Scheduled Tasks)
foreach ($t in (Get-ScheduledTask -ErrorAction SilentlyContinue)) {
    $hit = Test-Match $t.TaskName
    if (-not $hit) {
        foreach ($a in @($t.Actions)) {
            if (Test-Match ([string]$a.Execute) -or Test-Match ([string]$a.Arguments)) { $hit = $true }
        }
    }
    if ($hit) { [void]$plan.Add([pscustomobject]@{ Kind = 'ScheduledTask'; Path = $t.TaskName; Name = $null; Key = $null }) }
}

# 3) مفاتيح Run في الريجستري
$runKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
)
foreach ($k in $runKeys) {
    if (Test-Path $k) {
        $props = (Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).PSObject.Properties |
            Where-Object { $_.Name -notlike 'PS*' }
        foreach ($p in $props) {
            if ((Test-Match $p.Name) -or (Test-Match ([string]$p.Value))) {
                [void]$plan.Add([pscustomobject]@{ Kind = 'RunKey'; Path = "$k :: $($p.Name)"; Name = $p.Name; Key = $k })
            }
        }
    }
}

if ($plan.Count -eq 0) {
    Write-Host "  مفيش حاجة نمسحها — ويندوز نضيف خلاص."
    if (Get-Service VBoxAutostart -ErrorAction SilentlyContinue) {
        Write-Host "  ℹ ملاحظة: خدمة VBoxAutostart موجودة (مش من عندنا). لو بتشغّل VM تلقائيًا: Stop-Service VBoxAutostart; Set-Service VBoxAutostart -StartupType Disabled"
    }
    exit 0
}

foreach ($item in $plan) { Write-Host ("  - {0}: {1}" -f $item.Kind, $item.Path) }

if (-not $Yes) {
    $ans = Read-Host "`nمتأكد؟ اكتب yes للمتابعة"
    if ($ans -ne 'yes') { Write-Host "اتلغى — مفيش حاجة اتغيرت."; exit 0 }
}

Write-Host "`n==> بمسح" -ForegroundColor Cyan
foreach ($item in $plan) {
    try {
        switch ($item.Kind) {
            'Startup' {
                Remove-Item -LiteralPath $item.Path -Force -ErrorAction Stop
                Write-Host "  ✔ اتشال ملف Startup: $($item.Path)"
            }
            'ScheduledTask' {
                Unregister-ScheduledTask -TaskName $item.Path -Confirm:$false -ErrorAction Stop
                Write-Host "  ✔ اتشالت المهمة المجدولة: $($item.Path)"
            }
            'RunKey' {
                Remove-ItemProperty -Path $item.Key -Name $item.Name -Force -ErrorAction Stop
                Write-Host "  ✔ اتشال من Run: $($item.Path)"
            }
        }
    }
    catch { Write-Host "  ⚠ مقدرتش أمسح $($item.Path): $($_.Exception.Message)" }
}

if (Get-Service VBoxAutostart -ErrorAction SilentlyContinue) {
    Write-Host "`n  ℹ خدمة VBoxAutostart موجودة. لو مش عايز أي VM يقوم لوحده:"
    Write-Host "     Stop-Service VBoxAutostart -ErrorAction SilentlyContinue; Set-Service VBoxAutostart -StartupType Disabled"
}

Write-Host "`n  اتمسح. شغّل المثبت من الأول." -ForegroundColor Green
