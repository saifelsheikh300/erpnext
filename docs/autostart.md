# التشغيل التلقائي — الحلقة كاملة في التلات بيئات

الهدف: **تفتح الجهاز → ERPNext شغال على <http://localhost:8000> من غير ما تلمس حاجة.**

الحلقة على ويندوز 10/11 + WSL:

```
تسجيل الدخول في ويندوز
  └─ ملف Startup: start-erpnext-on-logon.vbs  (بيشغّل WSL مخفي)
       └─ systemd جوه WSL (لازم systemd=true في /etc/wsl.conf)
            └─ الخدمات: erpnext / erpnext-redis / erpnext-worker / erpnext-scheduler (enabled)
                 └─ السايت على المنفذ 8000
```

لو أي حلقة في السلسلة دي مكسورة، السايت مش هيقوم. الأمر اللي تحت بيقولك مكسور فين بالظبط.

---

## ١) ويندوز 10/11 (WSL)

**التفعيل (أمر واحد جوه أوبونتو):**
```bash
bash ~/enable-autostart.sh
```

بيعمل: يفعّل الخدمات الأربعة (`systemctl enable`)، يضيف `systemd=true` في `/etc/wsl.conf`، وينسخ `start-erpnext-on-logon.vbs` في مجلد Startup بتاع ويندوز.

**مهم — مرة واحدة بس:** بعد تفعيل `systemd`، لازم من **PowerShell**:
```powershell
wsl --shutdown
```
وبعدها افتح Ubuntu تاني. من غير الخطوة دي systemd مش هيلاقي الإعداد الجديد.

**الفحص (الأهم):**
```bash
bash ~/check-autostart.sh
```
أو من ناحية ويندوز:
```powershell
powershell -ExecutionPolicy Bypass -File check-autostart.ps1
```
بيقولك: ملف Startup موجود؟ systemd شغال؟ كل خدمة enabled و active؟ المنفذ 8000 بيرد 200؟ — وجنب كل بند ناقص الحل بتاعه.

**الإلغاء:**
```bash
sudo systemctl disable erpnext erpnext-redis erpnext-worker erpnext-scheduler
rm -f "/mnt/c/Users/$USER/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup/start-erpnext-on-logon.vbs"
```
أو على ويندوز: `powershell -ExecutionPolicy Bypass -File reset-windows.ps1`

---

## ٢) ويندوز 7 (VirtualBox + أوبونتو)

جوه الـVM: نفس أمر أوبونتو (`bash ~/enable-autostart.sh` أو `sudo systemctl enable ...`)، لأن الـVM نفسها بتقوم بـ systemd عادي.

اللي ناقص على ويندوز: **تشغيل الـVM** أول ما تسجّل الدخول:
```powershell
powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName "ERPNext"
```
بيعمل Scheduled Task اسمه `ERPNext-VBox-<اسم الـVM>` بيشغّل:
```
VBoxManage startvm "<اسم الـVM>" --type headless
```

**الفحص:** `check-autostart.ps1` (بيقوله لو المهمة موجودة).
**الإلغاء:**
```powershell
powershell -ExecutionPolicy Bypass -File autostart-vbox.ps1 -VMName "ERPNext" -Remove
```

---

## ٣) لينكس عادي (سيرفر/سطح مكتب)

```bash
sudo systemctl enable erpnext erpnext-redis erpnext-worker erpnext-scheduler
sudo systemctl start  erpnext erpnext-redis erpnext-worker erpnext-scheduler
bash ~/check-autostart.sh
```

**الإلغاء:**
```bash
sudo systemctl disable erpnext erpnext-redis erpnext-worker erpnext-scheduler
```

---

## أعطال شائعة وسببها الحقيقي

| العرض | السبب | الحل |
|---|---|---|
| بتفتح الجهاز والسايت مش شغال | ملف Startup مش موجود | `bash ~/enable-autostart.sh` ثم `check-autostart.sh` |
| ملف Startup موجود والسايت مش شغال | systemd مش شغال في WSL | `systemd=true` في `/etc/wsl.conf` ثم `wsl --shutdown` مرة واحدة |
| الخدمات enabled بس مش active | systemd مش PID 1 | نفس اللي فوق |
| الخدمات شغالة والمنفذ مش بيرد | السايت نفسه وقع | `bash ~/doctor.sh` |
| بيشتغل بعد `wsl` يدوي بس | ملف Startup مش شغال (صلاحيات/اسم مستخدم) | شغّل `check-autostart.ps1` وشوف مسار الملف |
| VirtualBox مش بيقوم | مفيش Scheduled Task | `autostart-vbox.ps1 -VMName "..."` |
