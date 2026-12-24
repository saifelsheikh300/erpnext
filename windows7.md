**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# ويندوز ٧: تثبيت ERPNext في Ubuntu Server داخل VirtualBox

## الفهرس

1. [**ابدأ من هنا — التركيب في خطوات**](#ابدأ-من-هنا--التركيب-في-خطوات) ← ده المسار اللي بتمشي عليه
2. [لو حاجة مش شغالة](#لو-حاجة-مش-شغالة)
3. [أعطال وحلول](#أعطال-وحلول)
4. [مراجع وملاحظات](#مراجع-وملاحظات)

**كل حاجة بين `< >` بتستبدلها بحاجتك** (زي `<اسم-اليوزر-في-أوبونتو>`). الجدول الكامل في آخر الملف.

## ابدأ من هنا — التركيب في خطوات

### ١) اتأكد إن المحاكاة الافتراضية مفعّلة

```bat
wmic cpu get name,VirtualizationFirmwareEnabled
```

لازم تشوف **`TRUE`**. لو `FALSE`، شوف العطل **١**.

### ٢) ثبّت VirtualBox 6.1.50

https://download.virtualbox.org/virtualbox/6.1.50/VirtualBox-6.1.50-161033-Win.exe

**Next** في كل شاشة، و**Yes** لو سأل عن Network Interfaces أو Missing Dependencies، و**Finish** في الآخر. لو طلب إعادة تشغيل ويندوز، اعملها.

### ٣) نزّل Ubuntu Server 24.04

https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso

حوالي **3.8 جيجا**. ده **Ubuntu Server**، مش Desktop.

### ٤) أنشئ الجهاز

| الشاشة | اللي تختاره |
| --- | --- |
| Name | `ERPNext` |
| Type / Version | **Linux** / **Ubuntu (64-bit)** |
| Memory | **2560 MB** |
| Hard disk | **Create a virtual hard disk now** → **VDI** → **Dynamically allocated** → **40.00 GB** |

بعد **Create**، من **Settings**:

- **System → Processor:** خليها **2**.
- **Network → Adapter 1:** علّم **Enable Network Adapter**، و**Attached to: NAT**.
- **Advanced → Port Forwarding → +:** Name `ERPNext`، Protocol `TCP`، Host IP `127.0.0.1`، Host Port `8000`، Guest Port `8000` (Guest IP فاضية).

### ٥) ركّب ملف الأوبونتو وشغّل

**Settings → Storage → Controller: IDE → Empty** → أيقونة القرص → **Choose a disk file...** → اختار الـISO → **OK** → **Start**.

### ٦) ثبّت Ubuntu — اختيارات الشاشات

1. GRUB → **Try or Install Ubuntu Server** → **Enter**.
2. Language → **English**.
3. Keyboard → **English (US)** → **Done**.
4. Type of install → **Ubuntu Server** (مش `minimized`).
5. Network → سيب DHCP زي ما هي → **Done** (ولو ظهر **Continue** اضغطه).
6. Proxy → سيبها فاضية → **Done**.
7. Mirror → سيب الافتراضي → **Done**.
8. Storage → **Use an entire disk** → القرص **40 جيجا** → سيب LVM معلّم والتشفير فاضي → **Done** → **Continue**.
9. Profile → اسمك، **Your server's name** = `erpnext`، **Pick a username** = `<اسم-اليوزر-في-أوبونتو>`، والباسورد مرتين (مش بيظهر وانت بتكتب).
10. SSH → علّم **Install OpenSSH server** بالمسافة → **Done**.
11. Snaps → من غير أي اختيار → **Done**.
12. لما يخلص: **Reboot Now** → **Enter**. وقبل الـEnter من قائمة النافذة: **Devices → Optical Drives → Remove disk from virtual drive**.

### ٧) ادخل على النظام

عند `erpnext login:` اكتب `<اسم-اليوزر-في-أوبونتو>`، وبعدها `<باسورد-أوبونتو>`.

### ٨) افتح SSH

**Devices → Network → Network Settings → Advanced → Port Forwarding → +:**

| Name | Protocol | Host IP | Host Port | Guest IP | Guest Port |
| --- | --- | --- | --- | --- | --- |
| `ssh` | `TCP` | `127.0.0.1` | `2222` | فاضية | `22` |

**OK**، وبعدها في كونسول VirtualBox:

```bash
sudo apt update && sudo apt install -y openssh-server && sudo systemctl enable --now ssh
```

لو رجع `Unit file ssh.service does not exist`، شوف العطل **٩**.

### ٩) اتصل بـPuTTY

https://the.earth.li/~sgtatham/putty/latest/w64/putty.exe

**Host Name** `127.0.0.1`، **Port** `2222`، **Connection type** `SSH` → **Open** → **Accept** للمفتاح → `<اسم-اليوزر-في-أوبونتو>` والباسورد.
**اللصق في PuTTY:** كليك **يمين** بالماوس.

**ولما تقفل:** `sudo poweroff` — ومتقفلش نافذة VirtualBox من علامة **X**، لأن ده زي فصل الكهرباء وممكن يبوّظ الملفات.

### ١٠) الأمر الواحد

```bash
curl -fsSL https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh -o ~/install-bench-ubuntu.sh && { bash ~/install-bench-ubuntu.sh; bash ~/doctor.sh; }
```

هيسأل باسورد `sudo` **مرة واحدة**، وبعدها **١٦ محطة**، وبعد ما يخلص بيشغّل **`doctor.sh`** لوحده يصلّح أي حاجة عطلت (وممكن يستنى لحد ٥ دقايق لحد ما الخدمة تقوم). سيب PuTTY مفتوح وما تقفلش الجهاز — ممكن ياخد ساعة أو أكتر، ولو النت فصل شغّل نفس السطر تاني وهو بيكمّل من مكانه.

للتأكد إن الملف نزل سليم قبل التشغيل: `sha256sum ~/install-bench-ubuntu.sh` ولازم يطلع:

```text
12f9da6133fa040159811f372bc6caa205e480febfb4dc7d999a4d460e0de39b
```

**لو التركيب وقف في النص أو اتقطع** — الأمر ده بينزّل الملف تاني ويشغّل المثبّت لوحده (بيكمّل من المحطة اللي وقف عندها):

```bash
curl -fsSL https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh -o ~/install-bench-ubuntu.sh && bash ~/install-bench-ubuntu.sh
```

**ولو عايز تشغّل الفحص والإصلاح في أي وقت بعد كده:**

```bash
bash ~/doctor.sh
```

### ١١) افتح النظام

```bash
sudo reboot
```

استنى **3 دقايق**، ولو الصفحة لسه مش بتفتح استنى **دقيقتين كمان**. بعدها من **كروم على ويندوز**:

```text
http://localhost:8000
```

- **Email:** `Administrator`
- **Password:** من `cat ~/erpnext-passwords.txt` (سطر `ADMINPASS`).

### ١٢) Tailscale (لو عايز تفتح من الموبايل)

أثناء التثبيت هيطلع سطر فيه لينك `https://login.tailscale.com/...` — **افتحه من متصفح ويندوز وسجّل دخول**. بعد التثبيت نفّذ:

```bash
sudo bash ~/src/erpnext-main/customizations/setup-remote.sh 8000
```

اللينك بيتكتب في `~/erpnext-links.txt`، وتفتحه من تطبيق Tailscale على الموبايل بنفس الحساب.

**Serve ولا Funnel؟**

- **Serve** — لينك `https://<host>.<tailnet>.ts.net` بيفتح **بس** من الأجهزة اللي داخلة بنفس حساب Tailscale. **خاص**، وده اللي المثبّت بيعمله لوحده.
- **Funnel** — نفس اللينك، بس **متاح على الإنترنت لأي حد يعرفه**، من غير تطبيق Tailscale ولا حساب.

**لو عايز تفتحه للعامة (Funnel):**

```bash
sudo tailscale funnel --bg 8000
```

**وللإيقاف:**

```bash
sudo tailscale funnel --bg off
```

**تحذير:** Funnel بيفتح صفحة دخول ERPNext للعامة. الباسورد المولّد قوي فده مقبول، لكن **لو اللينك اتنشر في أي مكان اقفله فورًا** بالأمر اللي فوق.

**ملاحظة:** الاتنين محتاجين الجهاز شغال ومتصل بالإنترنت. Serve بيتظبط تلقائي مع المثبّت؛ Funnel بتفعّله إنت.

### ١٣) التشغيل التلقائي مع ويندوز (اختياري)

**Win** → اكتب `PowerShell` → كليك يمين → **Run as administrator** → الصق ده مرة واحدة:

```powershell
$vbs = "$env:USERPROFILE\ERPNext.vbs"
$vb = @("C:\Program Files\Oracle\VirtualBox\VBoxManage.exe","C:\Program Files (x86)\Oracle\VirtualBox\VBoxManage.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($vb) {
  $name = ((& $vb list vms) | Select-Object -First 1) -replace '^"([^"]+)".*$','$1'
  $l1 = 'Set sh = CreateObject("WScript.Shell")'
  $l2 = 'sh.Run """' + $vb + '"" startvm ""' + $name + '"" --type headless", 0, False'
  Set-Content -Path $vbs -Value @($l1,$l2) -Encoding ASCII
  Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'ERPNext' -Value ('wscript.exe "' + $vbs + '"')
  Write-Host "VM: $name"
  Write-Host "File exists: $(Test-Path $vbs)"
  Write-Host "Registry: $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').ERPNext)"
} else { Write-Host "VBoxManage not found" }
```

الملف بيتكتب في **مجلد المستخدم** (`C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext.vbs`) والتشغيل التلقائي بيتسجّل في **الريجستري**، مش في مجلد Startup.

لازم تشوف **٣ سطور**:
1. **`VM:`** وبعده اسم الجهاز
2. **`File exists: True`**
3. **`Registry:`** وبعده `wscript.exe "C:\Users\...\ERPNext.vbs"`

لو `File exists: False` أو سطر الريجستري فاضي، يبقى البلوك ما اشتغلش — شوف العطل **١٩**.

### وجوه أوبونتو — خلّي الخدمات تقوم لوحدها

ده الجزء اللي جوه الـVM (أوبونتو). البلوك اللي فوق بيشغّل الـVM، والبلوك ده بيخلّي الخدمات تقوم جواها — الاتنين مع بعض هما اللي بيخلّوا كل حاجة تقوم من غير تدخل.

### خلّي الخدمات تقوم لوحدها (التشغيل التلقائي)

الأوامر دي جوه أوبونتو بتخلّي السيرفر يقوم لوحده مع كل تشغيل، من غير ما تفتح أوبونتو ولا تكتب أي حاجة:

```bash
sudo systemctl enable erpnext erpnext-worker erpnext-scheduler erpnext-redis
sudo systemctl start  erpnext erpnext-worker erpnext-scheduler erpnext-redis
systemctl is-active   erpnext erpnext-worker erpnext-scheduler erpnext-redis
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8000
```

- **الأول (`enable`)** بيفعّل التشغيل التلقائي — الخدمات هتقوم لوحدها مع كل تشغيل للجهاز.
- **التاني (`start`)** بيشغّلهم دلوقتي من غير ما تعيد تشغيل الجهاز.
- **التالت (`is-active`)** لازم يطلّع `active` **أربع مرات**.
- **الرابع (`curl`)** لازم يطلّع `200`.

لو الرقم مش `200`، شوف العطل **١٤** (الفحص الذاتي).

الجهاز بياخد **١٠ لـ١٢ دقيقة** لحد ما يبقى جاهز بعد تشغيل ويندوز، فاستنى قبل ما تفتح الموقع.

### ١٤) الفحص الذاتي

```bash
bash ~/doctor.sh
```

بيفحص كل حاجة ويصلّح اللي ينفع يتصلّح. التفاصيل في آخر الملف.

---

## لو حاجة مش شغالة

**الأمر الواحد في ١٠ مش شغال؟** جرّب بالترتيب ده:

1. **`curl: command not found`** → `sudo apt install -y curl` وبعدها أعد الأمر.
2. **الشبكة في الـVM مش بتنزّل** → انقل الملف من ويندوز بـ`pscp` (تحت).
3. **`pscp` نفسه مش شغال** → المجلد المشترك (تحت).

### pscp: نقل الملف من ويندوز

نزّل `pscp.exe` (أداة نقل من نفس مطوّر PuTTY، مش محتاجة تثبيت):

https://the.earth.li/~sgtatham/putty/latest/w64/pscp.exe

نزّل السكريبت من المتصفح على ويندوز، وبعدين في `cmd`:

```bat
"C:\Program Files\PuTTY\pscp.exe" -P 2222 "C:\Users\<اسم-اليوزر-في-ويندوز>\Downloads\install-bench-ubuntu.sh" <اسم-اليوزر-في-أوبونتو>@127.0.0.1:/home/<اسم-اليوزر-في-أوبونتو>/
```

أول مرة اكتب **`y`** لمفتاح الجهاز، وبعدها باسورد أوبونتو. وفي PuTTY:

```bash
bash ~/install-bench-ubuntu.sh
```

### المجلد المشترك

1. على ويندوز اعمل مجلد:

```text
C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext-Transfer
```

وانقل فيه ملف `install-bench-ubuntu.sh`.

2. في VirtualBox (والجهاز **مقفول**): **Settings → Shared Folders** → **+** → **Folder Path** = المجلد، و**Folder Name** = `erpnext-share` بالحرف، وعلّم **Auto-mount** و**Make Permanent**.

3. شغّل الجهاز، وفي PuTTY:

```bash
sudo mkdir -p /mnt/share && sudo mount -t vboxsf erpnext-share /mnt/share
sudo cp /mnt/share/install-bench-ubuntu.sh ~/ && sudo chown "$USER:$USER" ~/install-bench-ubuntu.sh
bash ~/install-bench-ubuntu.sh
```

**ليه النسخ للهوم؟** لأن مجلدات المشاركة ملك `root` ومجموعة `vboxsf` بصلاحية 0770، والمستخدم العادي مش عضو فيها — فلو شغّلت الملف من `/mnt/share` على طول هيطلع **`Permission denied`**.
**ومتشغّلوش بـ`sudo bash`** — المثبّت بيرفض يشتغل بـroot ويطبع: «متشغّلش السكربت بـ sudo أو كـ root».

### Guest Additions (لازم للمجلد المشترك)

```bash
sudo apt install -y virtualbox-guest-utils
lsmod | grep vbox
modinfo vboxsf >/dev/null && echo "vboxsf ok"
```

- لو طلع `vboxsf ok`، تمام.
- لو `Module vboxsf not found`: من نافذة الـVM **Devices → Insert Guest Additions CD image**، وبعدها:

```bash
sudo mkdir -p /media/cdrom && sudo mount /dev/cdrom /media/cdrom
sudo apt install -y build-essential linux-headers-$(uname -r)
sudo /media/cdrom/VBoxLinuxAdditions.run
sudo reboot
```

- ولو `apt` قال **`Unable to locate package virtualbox-guest-utils`**، يبقى `multiverse` مش مفعّل:

```bash
sudo add-apt-repository multiverse && sudo apt update
```

---

## أعطال وحلول

دي كل عقبة قابلتنا فعلًا وإحنا بنجهّز الجهاز، بالرسالة اللي ظهرت بالحرف والحل.

**كل عطل مكتوب بنفس الترتيب:** العنوان، **البيئات** اللي بيحصل فيها، **الأعراض** اللي إنت شايفها، **السبب**، **الحل**، و**أمر التحقق** اللي يتأكد إن المشكلة اتحلت. ولو الحل بيختلف من بيئة لبيئة، مكتوب صريح.

**نسخة مختصرة من كل أعطال النهاردة في مكان واحد:** [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

### ١) VirtualBox 7 مش بيشتغل على ويندوز ٧ كـhost
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** VirtualBox 7 بيدعم ويندوز 10 و11 بس، فمش هيتثبت على ويندوز 7 كجهاز مضيف.
**الحل:** استخدم **VirtualBox 6.1.50**. متستخدمش **6.1.46** (بسببها شاشة زرقاء BSOD)، و**6.1.45 مش موجودة أصلًا** في أرشيف أوراكل.

**أمر التحقق:** `"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" --version` لازم يطلع `6.1.50`.

### ٢) شاشة الذاكرة بتاخد 1024 الافتراضية
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** شاشة الذاكرة بتفتح على `1024 MB`، ولو سيبتها الجهاز هيبقى بطيء جدًا والبناء ممكن يقع.
**الحل:** اكتب `2560` في الخانة. ولو جهازك فيه 8 جيجا، **لسه حط 2560** عشان تحاكي جهاز إبراهيم وتشوف نفس اللي هو هيشوفه.

**أمر التحقق:** **Settings ← System ← Motherboard** لازم تكون `2560 MB`.

### ٣) شاشة المعالج بتاخد 1 CPU
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** القيمة الافتراضية `1 CPU`، والبناء محتاج أكتر.
**الحل:** زوّدها لـ`2` بسهم الزيادة (السهم اللي على اليمين).

**أمر التحقق:** **Settings ← System ← Processor** لازم تكون `2 CPU`.

### ٤) نسيت تركيب ملف الأوبونتو في الجهاز
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** الجهاز بيقلع ومفيش حاجة، أو بيقول مفيش نظام.
**الحل:** **Settings → Storage → Controller IDE → Empty → أيقونة الاسطوانة (CD) → Choose a disk file**، واختار ملف الـISO بتاع أوبونتو.

**أمر التحقق:** **Settings ← Storage** لازم تحت Controller IDE يكون فيه ملف الأوبونتو.

### ٥) رسالة remove the installation medium بعد التثبيت
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض (الرسالة اللي ظهرت):**

```text
Please remove the installation medium, then press ENTER
Failed unmounting cdrom.mount
```

**الحل:** من نافذة VirtualBox: **Devices → Optical Drives → Remove disk from virtual drive**، وبعدها اضغط **Enter** في شاشة أوبونتو.
**ملاحظة:** رسالة `Failed unmounting cdrom.mount` **مش خطأ حقيقي**، بتحصل لأن القرص اتشال من تحت النظام — كمّل عادي.

**أمر التحقق:** بعد الدخول: `lsblk` مش هيوريك قرص الـISO خلاص.

### ٦) شاشة تقسيم القرص
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** خايف تختار غلط في شاشة الـstorage.
**الحل:** سيب **Use an entire disk** و**LVM** زي ما هما، وسيب التشفير (encryption) **فاضي**.
**ملاحظة:** أوبونتو بيخصص حوالي **19 جيجا** للـ`/` من الـ40 جيجا، وده كفاية.

**أمر التحقق:** بعد التثبيت: `df -h /` لازم يوريك حوالي `19G`.

### ٧) مفيش ماوس ولا واجهة رسومية
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** الشاشة نص أسود، مفيش ماوس ولا أيقونات، وتحس إن التثبيت باظ.
**الحل:** ده طبيعي. أوبونتو Server مفيهاش واجهة رسومية أصلًا، وكل الشغل بالأوامر.

**أمر التحقق:** `echo $TERM` بيرجع قيمة زي `linux`، وده طبيعي في أوبونتو سيرفر.

### ٨) مفيش لصق في كونسول VirtualBox
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** `Ctrl+V` و`Ctrl+Shift+V` مش بيشتغلوا، والـ**Shared Clipboard** محتاج واجهة رسومية عشان يشتغل، وإحنا مش مركّبين واجهة.
**الحل:** استخدم **SSH وPuTTY** زي القسم ٧. بعدها اللصق كليك يمين.

**أمر التحقق:** من PuTTY كليك يمين بيلزق، وده الاختبار.

### ٩) Unit file ssh.service does not exist
**البيئات:** التلات بيئات (ويندوز ٧ + VirtualBox، ويندوز ١٠/١١ + WSL، لينكس)


**الأعراض (الرسالة اللي ظهرت):**

```text
Unit file ssh.service does not exist
```

**الأعراض:** الأمر `sudo systemctl enable --now ssh` بيرفض يشتغل بعد تثبيت `openssh-server` على طول.
**الحل:** نفّذ `sudo systemctl daemon-reload` **الأول**، وبعدها `sudo systemctl enable --now ssh` تاني.

**أمر التحقق:** `systemctl is-enabled ssh` لازم يطلع `enabled`.

### ١٠) Invalid operation install-y
**البيئات:** التلات بيئات


**الأعراض (الرسالة اللي ظهرت):**

```text
E: Invalid operation install-y
```

**الأعراض:** ناقصة مسافة بين `install` و`-y`.
**الحل:** اكتب `sudo apt install -y openssh-server` (مسافة قبل `-y`).

**أمر التحقق:** `which sshd` لازم يرجّع مسار.

### ١١) mount -t vboxsf بيفشل
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض (الرسالة اللي ظهرت):**

```text
mounting failed with the error: No such file or directory
Host rejected mount with error -2
```

**الأعراض:** المجلد المشترك مش مضاف أصلًا في VirtualBox، أو المسار اللي في الـHost مش موجود على الجهاز.
**الحل:** **Devices → Shared Folders → Shared Folders Settings**، ضيف المجلد، واتأكد إن **Folder Path** موجود فعلًا على ويندوز (افتحه من ويندوز الأول).

**أمر التحقق:** `ls /media` لازم يوريك `sf_<اسم-المشاركة>`.

### ١٢) اسم المجلد المشترك لازم يطابق الأمر بالحرف
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** لينكس حساس لحالة الحروف، فلو اسم المشاركة مش زي اللي في الأمر بالظبط، الربط بيفشل.
**الحل:** في الدليل ده اسم المشاركة `erpnext-share` والمجلد على ويندوز `ERPNext-Transfer`. لو سمّيت المشاركة باسم تاني (مثلًا `ERPNext-Transfer`)، الأمر يبقى:

```bash
sudo mkdir -p /mnt/share && sudo mount -t vboxsf ERPNext-Transfer /mnt/share
```

اعرف الاسم الحقيقي للمشاركة من:

```bash
ls /media
```

هتلاقي مجلد اسمه `sf_<اسم-المشاركة>`.

**أمر التحقق:** `ls /media` والاسم لازم يطابق اللي في أمر الـ`mount` بالحرف.

### ١٣) Permission denied على /media/sf_*
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض (الرسالة اللي ظهرت):**

```text
Permission denied
```

**الأعراض:** مجلدات المشاركة ملك `root` ومجموعة `vboxsf`، والمستخدم العادي مش عضو فيها.
**الحل:** استخدم `sudo` مع الأمر، أو ضيف المستخدم للمجموعة:

```bash
sudo usermod -aG vboxsf <اسم-اليوزر-في-أوبونتو>
```

**بدّل `<اسم-اليوزر-في-أوبونتو>` باسم اليوزر بتاعك**، وبعدها اعمل خروج ودخول تاني (أو `sudo reboot`) عشان الصلاحية تتطبّق.

**أمر التحقق:** `id -nG` لازم يبقى فيه `vboxsf`.

### ١٤) لينك raw من جيت هاب بيفتح الملف كنص
**البيئات:** التلات بيئات


**الأعراض:** لينك `raw.githubusercontent.com` بيعرض الملف في المتصفح كنص، مش بينزّله، والملف بيتحفظ غلط.
**الحل:** استخدم لينك الـ**Release asset** (بينزّل على طول، ومن غير تسجيل دخول):

```text
https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh
```

أو الأفضل: متعملش تنزيل يدوي أصلًا — الأمر الواحد اللي في **خطوة ١٠** بينزّله ويشغّله جوه الأوبونتو.

**أمر التحقق:** `curl -sIL -o /dev/null -w '%{http_code}' https://github.com/saifelsheikh300/erpnext-15/releases/download/installer-latest/install-bench-ubuntu.sh` لازم يطلع `200`.

### ١٥) أي أمر فيه /home/saif أو id -u saif بيفشل عند إبراهيم
**البيئات:** التلات بيئات


**الأعراض:** اسم المستخدم في جهازك مش زي جهاز إبراهيم، فأي مسار ثابت بيفشل.
**الحل:** استخدم `$HOME` و`$(id -u)` بدل الأسماء الثابتة. المثبّت في الريبو متعدّل خلاص وبيستخدم `$HOME` و`$USER`، فشغّله زي ما هو.

**أمر التحقق:** `grep -c '/home/saif' ~/install-bench-ubuntu.sh` لازم يطلع `0`.

### ١٦) الموقع شغال بس الشريط العلوي (البار اللي فوق) مش ظاهر
**البيئات:** التلات بيئات


**الأعراض:** كل حاجة بتشتغل — الـWorkspaces والقوايم والفورم — بس الشريط العلوي اللي فيه البحث والجرس وصورة المستخدم مش موجود خالص.
**السبب:** في Frappe v15 الشريط ده بيتبني في `desk.js` بشرط واحد:

```js
if (frappe.boot && frappe.boot.home_page !== "setup-wizard") {
    frappe.frappe_toolbar = new frappe.ui.toolbar.Toolbar();
}
```

وقيمة `home_page` بتتقرأ من إعداد اسمه `desktop:home_page`. لو الـsetup wizard ما اكتملش على السايت، القيمة بتفضل `setup-wizard` → الشريط ما بيتبنيش، من غير أي رسالة خطأ.
**الحل** (٣ أوامر في كونسول الأوبونتو):

```bash
cd ~/frappe/frappe-bench
bench --site site1.local execute frappe.db.set_default --kwargs "{'key':'desktop:home_page','value':'workspace'}"
bench --site site1.local execute frappe.db.set_value --kwargs "{'doctype':'Installed Application','name':'erpnext','fieldname':'is_setup_complete','value':1}"
bench --site site1.local clear-cache
```

وبعدها اعمل تحديث للمتصفح بـ`Ctrl+Shift+R`. المثبّت من إصدار ٢٣ ديسمبر بيعمل الخطوة دي لوحده، و`doctor.sh` بيكشف الحالة دي ويصلّحها لوحده (الإصلاح هو الوضع الافتراضي فيه، و`--no-repair` هو اللي بيوقف الإصلاح).
**للتأكد بسرعة:** افتح الموقع، `F12` → `Console`، واكتب `frappe.boot.home_page` — لو طلع `setup-wizard` يبقى ده السبب.

### ١٧) دوبل كليك على ملف التشغيل فتح النوت باد بدل ما يشغّل الجهاز
**البيئات:** ويندوز ٧ (وويندوز ١٠/١١ لو عملت اختصار .bat)


**الأعراض:** ويندوز ٧ مخبّي امتدادات الملفات، فالملف اتحفظ `ERPNext.bat.txt` (أو `ERPNext.vbs.txt`) وفتح في النوت باد.
**الحل:** امسح الملف، واعمل الطريقة اللي في **خطوة ١٣** بالأوامر الجاهزة. الأوامر بتكتب الملف من PowerShell، فمفيش امتداد غلط ولا نوت باد.

**أمر التحقق:** في PowerShell: `Get-Item "$env:USERPROFILE\ERPNext.vbs"` لازم يوريك `ERPNext.vbs` من غير `.txt`.

### ١٨) الجهاز مش بيقوم ومفيش أي رسالة
**البيئات:** ويندوز ٧ + VirtualBox


**الأعراض:** الملف بيشتغل مخفي، فلو الأمر فشل مش هتظهر أي رسالة — الجهاز ببساطة مش بيقوم.
**السبب الغالب:** الاسم اللي في `ERPNext.vbs` مش مطابق لاسم الجهاز في VirtualBox (مثلًا الملف فيه `ERPNext` والجهاز اسمه `erpnext` أو العكس، أو فيه أكتر من جهاز والأمر خد واحد تاني).
**الحل:** شغّل `"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" list vms` واقرا الاسم بالظبط، وبعدين افتح `ERPNext.vbs` بـNotepad وعدّل الاسم بين علامتي التنصيص اللي بعد `startvm`. أو أعِد **خطوة ١٣** من الأول، لأنها بتقرا الاسم لوحدها.

**أمر التحقق:** `"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" list vms` والاسم لازم يطابق اللي جوه الملف.

### ١٩) مجلد Startup رفض الملف بـAccess denied
**البيئات:** ويندوز ٧ (وويندوز ١٠/١١ لو استخدمت مجلد Startup)


**الأعراض (الرسالة اللي ظهرت):**

```text
Set-Content : Access to the path '...\Start Menu\Programs\Startup\ERPNext.vbs' is denied.
```

**الأعراض:** مجلد Startup محمي على ويندوز ٧ (وأحيانًا محمي بسياسة من برنامج الحماية)، فكتابة ملف فيه بتفشل — وأسوأ حاجة إن السطر اللي بعده ممكن يطبع `OK` ويخلّيك تفتكر إن كل حاجة تمام.
**الحل:** متكتبش في مجلد Startup خالص. استخدم الطريقة اللي في **خطوة ١٣**: الملف في `C:\Users\<اسم-اليوزر-في-ويندوز>\ERPNext.vbs` والتشغيل التلقائي مفتاح في الريجستري (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`).
**للتأكد:** `Test-Path "$env:USERPROFILE\ERPNext.vbs"` لازم يرجع `True`، و`(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').ERPNext` لازم يرجّع مسار الملف.
**ولو عايز تلغي التشغيل التلقائي:** `Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'ERPNext'`.

### ٢٠) الخدمة بتقع: فلاج `--host` غلط، والريدس بيموت بعد إعادة التشغيل
**البيئات:** التلات بيئات


**أعراض رقم ١ — الخدمة مش بتقوم خالص:**

```text
bench[1908]: Error: No such option '--host'. Did you mean '--port'?
erpnext.service: Main process exited, code=exited, status=2/INVALIDARGUMENT
```

يعني أمر `bench serve --host 0.0.0.0 --port 8000` مرفوض على النسخة اللي عندك. الصح `bench serve --port 8000` — وبيسمع على كل الواجهات (`0.0.0.0`) لوحده.

**أعراض رقم ٢ — الريدس بيموت بعد إعادة التشغيل:**

```text
Found left-over process 1234 (redis-server) in control group while starting unit. Ignoring.
```

السبب إن redis كان بيتشغّل من جوه خدمة `erpnext` نفسها، وsystemd بيموت أي عملية اتولدت جوه الوحدة لما تعيد تشغيلها — فالريدس بيموت والموقع والـworker والـscheduler بيقفوا.

**سبب تالت محتمل — Drop-In قديم:** لو حد عمل تصليح يدوي قبل كده، ممكن يكون فيه ملف `/etc/systemd/system/erpnext.service.d/override.conf` قديم. الملف ده **بيغلب** ملف الوحدة الأصلي، فحتى لو الوحدة اتكتبت صح الأمر القديم بيفضل شغال. **لو عندك override.conf قديم امسحه** — والسكربت تحت بيمسحه لوحده قبل ما يكتب الوحدات.

**الحل** — أمر واحد في كونسول الأوبونتو بيصلّح الاتنين مع بعض، من غير إعادة تثبيت:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/fix-services.sh | bash
```

الأمر بيكتب الخدمات من الأول: `erpnext-redis` (وحدة مستقلة بتشغّل redis على `11000` و`13000` من `config/redis_queue.conf` و`config/redis_cache.conf`، ونوعها `Type=forking` فمش بتموت مع إعادة تشغيل الموقع)، وبعدها `erpnext` بـ`bench serve --port 8000` من غير `--host`، وبعدها `erpnext-worker` و`erpnext-scheduler` — والترتيب مضمون بـ`After=` و`Wants=` (redis الأول، ثم الموقع، ثم الـworker والـscheduler). بيمسح الأول أي Drop-In قديم (`/etc/systemd/system/erpnext.service.d`)، وبعدها بيطبع حالة كل خدمة، ولو حاجة واقفة بيوريك آخر ٢٠ سطر لوج منها. مش بيعيد تثبيت ومش بيلمس الداتابيز، وينفع تشغله أكتر من مرة.

**أمر التحقق:** `systemctl is-active erpnext-redis erpnext erpnext-worker erpnext-scheduler` لازم يطلع أربع `active`.

### عندك نسخة احتياطية من جهاز تاني؟

لو معاك النسخة القديمة وعايز ترجّعها على الجهاز الجديد، مفيش داعي تعيد التثبيت بإيدك: حط الملفات في `~/backups` وشغّل أمر واحد. الخطوات كلها في [restore.md](restore.md).

---

## مراجع وملاحظات

### قبل ما تبدأ: ملاحظة أمان

Windows 7 وVirtualBox 6.1.50 وكروم 109 مش مسار آمن ومدعوم للاستخدام اليومي. VirtualBox 6.1.50 آخر إصدار 6.1 معروف إنه يشتغل على Windows 7، لكن Windows 7 مش نظام مضيف مدعوم رسميًا وممكن يفشل فحص الحماية (hardening). لو ظهرت رسالة hardening أو الجهاز رفض يقوم، شوف البدائل تحت. **ما تفتحش منفذ النظام على الإنترنت.**

### الـswap

المثبّت بيعمل swap 4 جيجا لوحده لو الرام أقل من 4 جيجا، ومش محتاج تعمل حاجة. للتأكد بعد التثبيت: `free -h` و`swapon --show`.

### دليل الرموز

| الرمز | معناه |
| --- | --- |
| `<اسم-اليوزر-في-ويندوز>` | اسم حساب ويندوز بتاعك — اللي بتلاقيه في `C:\Users` |
| `<اسم-اليوزر-في-أوبونتو>` | اللي كتبته في شاشة البروفايل |
| `<باسورد-أوبونتو>` | كلمة المرور اللي كتبتها في نفس الشاشة |

الأوامر اللي فيها `$HOME` أو `$(id -u)` أو `~/` بتشتغل لوحدها مع أي اسم.

### ليه 2560 ميجا وليه 4 جيجا

- Windows 7 بنسخة 64-bit، ومعالج يدعم Intel VT-x أو AMD-V، وتكون خاصية المحاكاة الافتراضية مفعّلة من BIOS/UEFI.
- 4 جيجا رام. هنخصص ٢٥٦٠ ميجا للـVM، والباقي لويندوز. اقفل البرامج والتبويبات غير الضرورية وقت التثبيت.
- **40 جيجا** مساحة فاضية على الأقل على قرص ويندوز، والقرص الافتراضي للـVM هيكون **40 جيجا**.
- إنترنت أثناء تنزيل الملفات والتثبيت الأول. التثبيت طويل، وقد يستغرق ساعات على جهاز 4 جيجا.
- إنترنت لتنزيل السكريبت (لينك عام، مفيش حاجة لتسجيل دخول) وحزم أوبونتو أثناء التثبيت.

Ubuntu Server 24.04 نفسه يقترح 3 جيجا رام أو أكثر، والقرص المقترح 25 جيجا أو أكثر. إعداد الـVM هنا أقل من توصية الذاكرة، لذلك توقّع بطئًا واحتمال توقف البناء إذا نفدت الذاكرة. [متطلبات Ubuntu Server الرسمية](https://ubuntu.com/server/docs/reference/installation/system-requirements/).

### الأداء على جهاز 4 جيجا

الـVM مخصص له 2.5 جيجا فقط، وده أقل من الذاكرة المقترحة لـUbuntu Server. السكريبت يحذّر لما الرام قليلة، ويضبط ذاكرة قاعدة البيانات تلقائيًا حسب الرام المتاحة. ده لا يضمن سرعة عالية: بناء الواجهة والتقارير قد يكونوا بطيئين، وممكن Windows نفسه يبقى بطيئًا لأن المتاح له حوالي 1.5 جيجا.

- اقفل البرامج والتبويبات غير الضرورية في ويندوز قبل تشغيل التثبيت أو بناء الواجهة.
- خليك على 2560 MB للـVM، ولا تزودها على حساب ويندوز.
- خلي مساحة القرص كافية. قرص الـVM ديناميكي لكنه ممكن يكبر لحد 40 جيجا.
- لو فشل البناء بسبب نفاد الذاكرة، اترك الخطأ ظاهرًا، اقفل البرامج الأخرى، ثم شغّل المثبّت مرة أخرى؛ هو مصمم يكمل من المرحلة التي توقّف فيها.

### لو الرام ضاقت أو البناء وقع (OOM)

علامات المشكلة: `Killed` وسط `bench build`، أو `Cannot allocate memory`، أو الجهاز بقى بطيء جدًا، أو الـVM قفل فجأة.

اتعامل بالترتيب ده:

1. **اتأكد إن الـswap شغال.** `free -h` و`swapon --show`. لو مفيش swap، شوف **أعطال وحلول**.
2. **اقفل أي حاجة شغالة على ويندوز**: المتصفحات، واتساب، أي برنامج مش محتاجه. سيب للـVM أكبر رام ممكنة.
3. **شغّل المثبّت تاني**: نفس السطر اللي في **خطوة ١٠** — مصمم يكمّل من المحطة اللي وقف عندها، مش من الأول.
4. **لو وقع في `bench build` بالتحديد**، جرّبه لوحده بعد ما تقفل كل حاجة:

   ```bash
   cd ~/frappe/frappe-bench && bench build
   ```

5. **زوّد الرام مؤقتًا** بس لو ويندوز عنده مساحة: اقفل الـVM، **Settings → System**، خلّي الذاكرة 3072 ميجا، شغّله، وكمّل. بعد ما تخلص رجّعها 2560.
6. **آخر حل:** ثبّت على جهاز تاني (ويندوز 10 أو لينكس) واستخدم كروم على ويندوز ٧ كشاشة بس، وافتح `http://<ip-الجهاز-التاني>:8000`.

**متزوّدش الرام فوق 2560 على جهاز 4 جيجا من غير ما تقفل ويندوز نفسه** — ويندوز هيعمل swap على القرص والجهاز هيبقى أبطأ من الأول.

### VirtualBox: النسخ والبدائل

دوس على اللينك الأول يبدأ التحميل على طول، وبعد ما تثبته دوس على التاني لو عايز توصّل فلاشة USB بالجهاز الافتراضي.

1. [تنزيل VirtualBox 6.1.50 لويندوز — ملف التثبيت، حوالي 107 ميجا](https://download.virtualbox.org/virtualbox/6.1.50/VirtualBox-6.1.50-161033-Win.exe)
2. [تنزيل Extension Pack — اختياري، حوالي 11 ميجا، بيدي دعم USB 2.0/3.0 للجهاز الافتراضي](https://download.virtualbox.org/virtualbox/6.1.50/Oracle_VM_VirtualBox_Extension_Pack-6.1.50-161033.vbox-extpack)

### معالج تثبيت VirtualBox — شاشة بشاشة

1. **Welcome to the Oracle VM VirtualBox Setup Wizard** → **Next**.
2. **Custom Setup** → سيب كل حاجة زي ما هي (كل المكوّنات مختارة) → **Next**.
3. **Warning: Network Interfaces** → **Yes**. (ده اللي بيعمل كرت الشبكة الافتراضي؛ ممكن الإنترنت يفصل ثواني.)
4. **Missing Dependencies** (لو ظهرت: Python core / Visual C++) → **Yes** ويحمّلها لوحده.
5. **Ready to Install** → **Install**.
6. **Oracle VM VirtualBox … Installation is complete** → **Finish**. (لو سأل عن إعادة تشغيل ويندوز، اعملها قبل ما تكمل.)

### Extension Pack (اختياري)

افتح VirtualBox → **File → Preferences → Extensions** → اضغط **+** → اختار `Oracle_VM_VirtualBox_Extension_Pack-6.1.50-161033.vbox-extpack` → **Install** → اقبل الرخصة (اسكرول لآخرها) → **I Agree**.

> باقي الملفات (نسخ لينكس وماك، وملف `SHA256SUMS`) في [مجلد VirtualBox 6.1.50 الرسمي](https://download.virtualbox.org/virtualbox/6.1.50/).

> **ملاحظة على النسخة:** 6.1.50 هي آخر نسخة 6.1، وهي شغالة تمام على ويندوز ٧ 64-bit — لو نزّلتها واشتغلت معاك، ما تغيّرهاش. المشكلة المعروفة بالـBSOD على ويندوز ٧ 64-bit في **6.1.46** بالتحديد، فمتستخدمهاش. ولو احتجت نسخة أقدم، **6.1.44** هي آخر نسخة قبل 6.1.46. (النسخة **6.1.45 مش موجودة** في أرشيف أوراكل الرسمي أصلًا.) و**متستخدمش VirtualBox 7** — مش بيشتغل على ويندوز ٧ كـhost.

> النسخة قديمة ومش بتتلقى تحديثات أمان حديثة. ما تستخدمهاش لتشغيل أجهزة افتراضية من مصادر مجهولة.

### ليه التشغيل التلقائي بـVBS مش اختصار عادي

الاختصار العادي بيشتغل قبل ما VirtualBox يجهّز خدماته، فالـVM مش بيقوم. الـVBS بينفّذ أمر التشغيل مباشرة ومن غير نافذة، وده اللي اشتغل فعليًا.

### اختصار كروم على الموقع (اختياري)

**اعمله بعد خطوة ١٣**، لأن أوامرها بتمسح محتوى مجلد Startup. اعمل اختصار في نفس المجلد (`shell:startup`)، وفي **Type the location of the item** اكتب:

```text
"C:\Program Files\Google\Chrome\Application\chrome.exe" http://localhost:8000
```

سمّيه `ERPNext` وخلص. خد بالك: كروم هيفتح على طول مع ويندوز، والـVM لسه بيقلع، فاستنى **١٠ لـ١٢ دقيقة** واعمل تحديث للصفحة لو ظهرت رسالة إن الموقع مش متاح.

**آخر نسخة كروم بتشتغل على ويندوز ٧ هي 109** (جوجل وقفت الدعم بعدها)، فمتحدّثش كروم أكتر من كده ومتتوقعش تحديثات أمان جديدة. لو حابب متصفح لسه بياخد تحديثات أمان على ويندوز ٧، استخدم **Firefox ESR 115**.

### الإنترنت والاستخدام من غير إنترنت

- يلزم الإنترنت أثناء التثبيت لتنزيل Ubuntu والحزم ومكونات ERPNext.
- بعد اكتمال التثبيت، يقدر المتصفح على نفس الكمبيوتر يفتح ERPNext محليًا من `http://localhost:8000` حتى لو الإنترنت فصل، بشرط أن ويندوز والـVM شغالان.
- الوصول من موبايل أو كمبيوتر آخر يعتمد على اتصال الشبكة المحلية وإعدادها، أما الوصول من خارج المكان فيحتاج إنترنت وإعداد وصول آمن منفصل. لا تفتح منفذ ERPNext مباشرة للإنترنت.
- ميزات النسخ أو الخدمات التي تعتمد على الإنترنت، مثل Dropbox، لا تعمل أثناء انقطاعه. بيانات ERPNext المحلية تظل على قرص الـVM.

### الفحص الذاتي بالتفصيل (doctor.sh)

**الفحص بيعمل تلقائي في آخر التثبيت، ولو حبيت تشغله تاني في أي وقت: `bash ~/doctor.sh`.**

`~/doctor.sh` ملف صغير (wrapper) المثبّت بيعمله، ووظيفته إنه بينادي على السكريبت الأصلي:

```text
~/src/erpnext-main/customizations/doctor.sh
```

يعني الاتنين بيشتغلوا، وأي خيارات بتكتبها على `~/doctor.sh` بتوصل للفحص الأصلي زي ما هي.

الفحص التلقائي في آخر التثبيت بيشتغل في **وضع القراءة فقط** — بيقرأ ويطبع بس، من غير ما يغيّر أي حاجة. أما `bash ~/doctor.sh` فبيفحص **ويصلّح** لوحده.

لتشغيل الفحص والإصلاح التلقائي:

```bash
bash ~/src/erpnext-main/customizations/doctor.sh \
  --site site1.local \\
  --bench ~/frappe/frappe-bench \\
  --port 8000
```

للفحص فقط من غير إصلاحات:

```bash
bash ~/src/erpnext-main/customizations/doctor.sh --no-repair
```

قد ينتظر الفحص حتى 5 دقائق بعد إعادة التشغيل قبل ما يعتبر خدمة متأخرة فاشلة. اقرأ الرسائل التي يطبعها، واحتفظ بها عند طلب المساعدة. لا تشغّل أوامر حذف قواعد البيانات كحل لمشكلة بدء التشغيل.## روابط مرجعية

- [VirtualBox 6.1.50 downloads](https://download.virtualbox.org/virtualbox/6.1.50/)
- [VirtualBox 6.1: أنظمة المضيف وخطوات التثبيت](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/installation.html)
- [VirtualBox 6.1: إعدادات الشبكة وتحويل المنافذ](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/networkingdetails.html)
- [VirtualBox 6.1: أمر بدء الجهاز headless](https://docs.oracle.com/en/virtualization/virtualbox/6.1/user/vboxmanage.html)
- [Ubuntu Server 24.04.5 ISO](https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso)
- [متطلبات Ubuntu Server 24.04](https://ubuntu.com/server/docs/reference/installation/system-requirements/)
- [Frappe Framework: التثبيت والمتطلبات](https://docs.frappe.io/framework/user/en/installation)

<!-- Commit message: Add complete Windows 7 VirtualBox and Ubuntu Server ERPNext setup guide -->
