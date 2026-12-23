**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز ١٠ / ١١: تركيب ERPNext في Ubuntu Server داخل VirtualBox

**نفس مسار [windows7.md](windows7.md) بالحرف** — نفس الـ١٤ خطوة، نفس الأوامر، نفس اللينكات. الملف ده فيه **الفروق الحقيقية بس**، ومش بيكرّر الشرح.

**فيه مسارين لويندوز ١٠/١١:** الملف ده بيمشي على **VirtualBox** (زي ويندوز ٧ بالظبط). ولو عايز مسار **WSL** (أوبونتو جوّه ويندوز من غير جهاز وهمي)، افتح [windows.md](windows.md).

## الفهرس

1. [الفروق الأربعة](#الفروق-الأربعة)
2. [المسار — الخطوات اللي بتختلف](#المسار--الخطوات-اللي-بتختلف)
3. [باقي الخطوات](#باقي-الخطوات)
4. [لو حاجة مش شغالة](#لو-حاجة-مش-شغالة)

## الفروق الأربعة

| # | الفرق | عند ويندوز ٧ |
| --- | --- | --- |
| ١ | **Hyper-V وWSL لازم يتقفلوا** — وإلا VirtualBox بيفشل أو يبقى بطيء جدًا | مش موجودين أصلًا |
| ٢ | **VirtualBox 7.1** بدل 6.1.50 | 6.1.50 آخر نسخة بتشتغل |
| ٣ | **PowerShell 5.1** موجود أصلًا | لازم تثبّته أو تستخدم `cmd` |
| ٤ | **متصفح حديث** (Chrome/Edge) — مفيش حد 109 | كروم 109 آخر نسخة |

## المسار — الخطوات اللي بتختلف

### ١) اتأكد إن المحاكاة الافتراضية مفعّلة

**Ctrl+Shift+Esc** → **Performance** → **CPU** → لازم تلاقي **Virtualization: Enabled**.

أو من PowerShell:

```powershell
Get-ComputerInfo -Property HyperVRequirementVirtualizationFirmwareEnabled
```

لو `False`، فعّلها من BIOS/UEFI (غالبًا **F2** أو **Del** أو **F10** وقت التشغيل): اسمها **Intel VT-x** أو **Intel Virtualization Technology**، أو **AMD-V / SVM Mode**. وفي ويندوز ١١ ممكن تكون متقفولة من **Windows Security → Device security → Core isolation** كمان.

### ٢) اقفل Hyper-V وWSL

من **PowerShell كـAdministrator**:

```powershell
dism.exe /Online /Disable-Feature:Microsoft-Hyper-V-All /NoRestart
```

```powershell
bcdedit /set hypervisorlaunchtype off
```

بعدها **Control Panel → Programs → Turn Windows features on or off** وشيل علامة: **Hyper-V**، **Windows Sandbox**، **Virtual Machine Platform**، **Windows Subsystem for Linux**.

وفي **Windows Security → Device security → Core isolation details**: اقفل **Memory integrity**.

**أعد تشغيل الجهاز** — من غير الريستارت ده VirtualBox مش هيشتغل.

للتأكد بعد الريستارت إن مفيش hypervisor شغال:

```powershell
bcdedit /enum {current}
```

لازم تلاقي `hypervisorlaunchtype    Off`.

### ٣) ثبّت VirtualBox 7.1

https://download.virtualbox.org/virtualbox/7.1.14/VirtualBox-7.1.14-170994-Win.exe

**Next** في كل شاشة، و**Yes** لو سأل عن Network Interfaces، و**Install** في الآخر.

### ٤) نزّل Ubuntu Server 24.04

https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso

### ٥) أنشئ الجهاز

نفس [خطوة ٤ في windows7.md](windows7.md#٤-أنشئ-الجهاز) بالحرف: الاسم `ERPNext`، النوع **Linux / Ubuntu (64-bit)**، الرام **2560 MB**، القرص **40 جيجا** ديناميكي، **Processor = 2**، **NAT**، وبورت فورواردنج `8000`.

> على ويندوز ١٠/١١ الافتراضي في VirtualBox بيبقى **4096 MB** — نزّلها لـ**2560** عشان تحاكي جهاز ٤ جيجا.

### ٦) ثبّت Ubuntu وافتح SSH

نفس [خطوة ٦](windows7.md#٦-ثبّت-ubuntu--اختيارات-الشاشات) و[خطوة ٧](windows7.md#٧-ادخل-على-النظام) و[خطوة ٨](windows7.md#٨-افتح-ssh) في windows7.md — الشاشات واحدة.

> لو كنت مفعّل **WSL** قبل كده، تأكد إنه اتقفل من الخطوة ٢، وإلا SSH على 2222 هيشتغل بس الـVM هيبقى بطيء جدًا.

### ٧) PuTTY والأمر الواحد

نفس [خطوة ٩](windows7.md#٩-اتصل-بputty) و[خطوة ١٠](windows7.md#١٠-الأمر-الواحد) — نفس `curl` ونفس البصمة.

### ٨) بعد التثبيت

نفس [خطوة ١١](windows7.md#١١-افتح-النظام) و[خطوة ١٢](windows7.md#١٢-tailscale-لو-عايز-تفتح-من-الموبايل) و[خطوة ١٣](windows7.md#١٣-التشغيل-التلقائي-مع-ويندوز-اختياري) و[خطوة ١٤](windows7.md#١٤-الفحص-الذاتي).

بلوك التشغيل التلقائي (PowerShell) شغال زي ما هو على PowerShell 5.1 — انسخه من [«لو حاجة مش شغالة ← التشغيل التلقائي (VBS)»](windows7.md#التشغيل-التلقائي-vbs).

## باقي الخطوات

كل حاجة تانية زي [windows7.md](windows7.md): نفس شاشات أوبونتو، نفس أوامر SSH، نفس أمر التركيب، نفس `~/erpnext-passwords.txt`، ونفس `http://localhost:8000`.

## لو حاجة مش شغالة

### VirtualBox بيفشل برسالة VT-x أو hypervisor

```powershell
systeminfo | findstr /i hyper
```

لو طلع **«A hypervisor has been detected»**، يبقى Hyper-V لسه شغال — ارجع لخطوة ٢ وأعد الريستارت.

### رسالة `VERR_VMX_MSR_ALL_VMX_DISABLED`

المحاكاة مقفولة من الـBIOS. ارجع لخطوة ١.

### VirtualBox بطيء جدًا أو بيهنج

ده غالبًا Hyper-V أو Memory integrity لسه شغالين. اتأكد من الخطوة ٢، واقفل **Docker Desktop** لو مثبّت (بيشغّل WSL).

### أعطال تانية

قسم «أعطال وحلول» في [windows7.md](windows7.md) فيه ١٨ عطل بالرسائل والحلول — كلها بتنطبق هنا.
