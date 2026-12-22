**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# المسح: إزالة أوبونتو أو ERPNext أو WSL

الملف ده للمسح بس: كل حالة مسح لوحدها، بأوامرها وطريقة التأكد إنها اتمسحت فعلًا.

**لو إنت لسه بتثبت، افتح [windows.md](windows.md) أو [linux.md](linux.md) بدلًا من ده.**

**قبل ما تمسح أي حاجة:** خد نسخة من أي بيانات محتاجها. المسح مش بيترجع.

---

## ١. مسح أوبونتو وWSL من ويندوز

**اعمل ده لو:** عايز تمسح أوبونتو كلها من الجهاز، ومعاها كل حاجة جواها.

> **تحذير:** ده بيمسح **كل** ملفات أوبونتو: الـbench، وقاعدة البيانات، وأي ملف كتبته جواها. مفيش رجوع.

### ١.١ شوف التوزيعات اللي عندك

افتح **PowerShell كمسؤول**.

**الأمر:**

```powershell
wsl -l -v
```

**المفروض يحصل بعده:** جدول فيه أسماء التوزيعات. خد الاسم اللي عايز تمسحه زي ما هو مكتوب.

### ١.٢ امسح التوزيعة

**الأمر:**

```powershell
wsl --unregister Ubuntu-24.04
```

**المفروض يحصل بعده:** رسالة إن العملية تمت، ومفيش أي خطأ.

### ١.٣ اتأكد إنها اتمسحت

**الأمر:**

```powershell
wsl -l -v
```

**إزاي تعرف إنه اتمسح فعلًا:** التوزيعة اللي مسحتها مش موجودة في الجدول خالص. لو الجدول فاضي أو بيقول مفيش توزيعات، يبقى خلص.

---

## ٢. مسح ERPNext من داخل أوبونتو (مع إبقاء أوبونتو)

**اعمل ده لو:** عايز تسيب أوبونتو زي ما هي، وتمسح ERPNext بس (تثبيت فاشل، أو بتبدأ من الأول).

افتح شباك أوبونتو، ونفّذ الأوامر بالترتيب.

### ٢.١ وقّف خدمة الموقع

**الأمر:**

```bash
sudo systemctl disable --now erpnext
```

**المفروض يحصل بعده:** مفيش رسالة خطأ. لو قال الخدمة مش موجودة، يبقى مش متثبتة أصلًا، كمّل عادي.

### ٢.٢ امسح ملف الخدمة

**الأمر:**

```bash
sudo rm -f /etc/systemd/system/erpnext.service
```

**المفروض يحصل بعده:** مفيش رسالة.

### ٢.٣ قول لـsystemd يقرا الملفات من جديد

**الأمر:**

```bash
sudo systemctl daemon-reload
```

**المفروض يحصل بعده:** مفيش رسالة.

### ٢.٤ وقّف قاعدة البيانات و Redis

**الأمر:**

```bash
sudo systemctl stop mariadb redis-server
redis-cli -p 11000 shutdown nosave 2>/dev/null || true
redis-cli -p 13000 shutdown nosave 2>/dev/null || true
```

**المفروض يحصل بعده:** مفيش رسالة.

### ٢.٥ امسح ملفات الـbench

**الأمر:**

```bash
rm -rf ~/frappe ~/src ~/hrms-off
```

**المفروض يحصل بعده:** مفيش رسالة. و`ls ~/frappe` بيقول مفيش المجلد.

### ٢.٦ شوف قواعد البيانات اللي عندك

**الأمر:**

```bash
sudo mariadb -e "SHOW DATABASES;"
```

**المفروض يحصل بعده:** جدول فيه قواعد البيانات، ومنها واحدة اسمها شبه `_1bd3e0294da19198`. خد الاسم ده بالحرف.

### ٢.٧ امسح قاعدة بيانات الموقع

**الأمر** (حط اسم القاعدة اللي شفته مكان `_1bd3e0294da19198`، بين علامتين backtick زي ما هو مكتوب):

```bash
sudo mariadb -e "DROP DATABASE \`_1bd3e0294da19198\`;"
```

**المفروض يحصل بعده:** مفيش رسالة.

### ٢.٨ رجّع مستخدم root لحالته الأصلية

**الأمر:**

```bash
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket; FLUSH PRIVILEGES;"
```

**المفروض يحصل بعده:** مفيش رسالة.

### ٢.٩ امسح ملف الباسوردات (اختياري)

**الأمر:**

```bash
rm -f ~/erpnext-passwords.txt
```

**المفروض يحصل بعده:** مفيش رسالة.

**إزاي تعرف إنه اتمسح فعلًا:** `ls ~/frappe` بيقول مفيش المجلد، و`systemctl status erpnext` بيقول الخدمة مش موجودة، و`sudo mariadb -e "SHOW DATABASES;"` مبقاش فيه قاعدة `_...` بتاعة الموقع.

**فاضل حاجة واحدة برة أوبونتو (في حالة WSL بس):** ملف التشغيل التلقائي في ويندوز. امسحه من مجلد Startup:

```bash
rm -f "/mnt/c/Users/kanare/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/start-erpnext-on-logon.vbs"
```

---

## ٣. مسح ERPNext من لينكس أصلي

**اعمل ده لو:** ERPNext متثبت على أوبونتو مباشرة (مش جوه ويندوز)، وعايز تمسحه.

نفس خطوات القسم ٢ بالظبط، بس من غير ملف Startup (مفيش ويندوز هنا). نفّذها بالترتيب ده:

### ٣.١ وقّف خدمة الموقع

```bash
sudo systemctl disable --now erpnext
```

### ٣.٢ امسح ملف الخدمة

```bash
sudo rm -f /etc/systemd/system/erpnext.service
```

### ٣.٣ حدّث systemd

```bash
sudo systemctl daemon-reload
```

### ٣.٤ وقّف قاعدة البيانات و Redis

```bash
sudo systemctl stop mariadb redis-server
redis-cli -p 11000 shutdown nosave 2>/dev/null || true
redis-cli -p 13000 shutdown nosave 2>/dev/null || true
```

### ٣.٥ امسح ملفات الـbench

```bash
rm -rf ~/frappe ~/src
```

### ٣.٦ شوف قواعد البيانات

```bash
sudo mariadb -e "SHOW DATABASES;"
```

### ٣.٧ امسح قاعدة بيانات الموقع

حط اسم القاعدة اللي شفته مكان `_1bd3e0294da19198`:

```bash
sudo mariadb -e "DROP DATABASE \`_1bd3e0294da19198\`;"
```

### ٣.٨ رجّع root لحالته الأصلية

```bash
sudo mariadb -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket; FLUSH PRIVILEGES;"
```

### ٣.٩ امسح ملف الباسوردات (اختياري)

```bash
rm -f ~/erpnext-passwords.txt
```

**إزاي تعرف إنه اتمسح فعلًا:** `ls ~/frappe` بيقول مفيش المجلد، و`systemctl status erpnext` بيقول الخدمة مش موجودة، و`sudo mariadb -e "SHOW DATABASES;"` مبقاش فيه قاعدة `_...` بتاعة الموقع.

### ٣.١٠ لو عايز تشيل الحزم نفسها (اختياري)

**خد بالك:** ده بيشيل MariaDB و Redis من الجهاز خالص، وأي برنامج تاني بيستخدمهم هيقف.

```bash
sudo apt-get purge -y mariadb-server mariadb-client redis-server
```

**إزاي تعرف إنه اتمسح فعلًا:** `mariadb --version` و`redis-cli --version` بيقولوا command not found.

### ٣.١١ لو عايز تشيل يوزر لينكس اللي عملته للنظام (اختياري وخطير)

**خد بالك:** ده بيمسح المستخدم وملفاته الشخصية كلها، وبيلغيه من الجهاز. لو ده مستخدمك الأساسي على الجهاز، متعملهوش. اعملها بس لو عملت مستخدم مخصوص لـERPNext.

```bash
sudo deluser --remove-home saif
```

**إزاي تعرف إنه اتمسح فعلًا:** `ls /home` مبقاش فيه `saif`.

---

## ٤. إزالة WSL نفسها من ويندوز

**اعمل ده لو:** عايز ترجّع الجهاز زي ما كان، من غير WSL خالص: لا توزيعات، ولا الميزة نفسها.

### ٤.١ اقفل WSL

في **PowerShell كمسؤول**:

```powershell
wsl --shutdown
```

**المفروض يحصل بعده:** مفيش رسالة، وكل شبابيك أوبونتو بتتقفل.

### ٤.٢ امسح أي توزيعة باقية

```powershell
wsl --unregister Ubuntu-24.04
```

**المفروض يحصل بعده:** رسالة إن العملية تمت. لو قال مفيش توزيعة بالاسم ده، يبقى مفيش حاجة تمسحها، كمّل.

### ٤.٣ اقفل ميزة WSL من ويندوز

```powershell
Disable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux
```

**المفروض يحصل بعده:** رسالة بتطلب ريستارت. اعمله.

### ٤.٤ اقفل ميزة الآلة الوهمية

```powershell
Disable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform
```

**المفروض يحصل بعده:** رسالة بتطلب ريستارت تاني. اعمله.

### ٤.٥ شيل تطبيق أوبونتو من قائمة ابدأ (اختياري)

```powershell
Get-AppxPackage *Ubuntu* | Remove-AppxPackage
```

**المفروض يحصل بعده:** مفيش رسالة، وتطبيق Ubuntu مش موجود في قائمة ابدأ.

**إزاي تعرف إنه اتمسح فعلًا:** بعد الريستارت، `wsl --status` بيقول إن WSL مش متاح أو مش متثبت، و`Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux` بيرجع `State : Disabled`.
