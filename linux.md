**الريبو:** <https://github.com/saifelsheikh300/erpnext>

# لينكس: تثبيت ERPNext v15 على أوبونتو

الملف ده للينكس: أوبونتو مباشرة على الجهاز.

**لو إنت على ويندوز 10 أو 11، افتح [windows.md](windows.md). ولو على ويندوز ٧، افتح [windows7.md](windows7.md). ولو عايز تمسح حاجة، [uninstall.md](uninstall.md).**

المتطلبات: أوبونتو 22.04 أو 24.04، ورام 4 جيجا الحد الأدنى (8 مريحة)، و20 جيجا مساحة فاضية، ونت. الوقت من 45 دقيقة لساعة ونص.

**لو أوبونتو على WSL في ويندوز 10 أو 11:** السيرفر يفضل شغال حتى بعد ما تقفل نافذة أوبونتو، لأنه بيبدأ مع ويندوز من ملف Startup.

## لو عندك ويندوز ٧

**ويندوز ٧ مالوش تثبيت مباشر.** لازم أوبونتو الأول، والطريق الوحيد عليه فيرتوال بوكس. اللينكات وخطوات الجهاز الوهمي كلها في [windows7.md](windows7.md)، وبعد ما أوبونتو يقوم، ارجع هنا وكمّل من الجزء ١.

---

## ١. نزّل الملفين

**مفيش أمر في الخطوة دي.** من كروم جوه أوبونتو، افتح اللينكين دول:

- **السكربت:** <https://github.com/saifelsheikh300/erpnext/blob/main/install-bench-ubuntu.sh> واضغط زر التنزيل (⤓).
- **ريبو التطبيق:** <https://github.com/saifelsheikh300/erpnext/archive/refs/heads/main.zip> (بينزّل على طول وإنت داخل بحسابك).

**المفروض يحصل بعده:** في `~/Downloads` فيه ملفين: `install-bench-ubuntu.sh` و`erpnext-main.zip`. سيب الـZIP مكانه، السكربت بيدوّر عليه هناك.

## ٢. انقل السكربت لمجلدك

**الأمر:**

```bash
cp ~/Downloads/install-bench-ubuntu.sh ~
```

**المفروض يحصل بعده:** مفيش أي رسالة. و`ls -l ~/install-bench-ubuntu.sh` بيوريك الملف.

## ٣. شغّل السكربت

**الأمر:**

```bash
bash ~/install-bench-ubuntu.sh
```

bench بيتثبت في `~/.local/bin`. لو الشل قال `command not found`، اتأكد إن `/home/USERNAME/.local/bin` موجود في PATH، وبدّل USERNAME باسم حساب أوبونتو.

Redis بتاع bench على 11000 و13000 بيشتغل تلقائي مع `bench start`؛ لو شغّلته بإيدك، اقفله قبل الخدمة.

لو الخدمة بتعمل restart، شوف `sudo journalctl -u erpnext -n 40 --no-pager`؛ لو ظهر `Address already in use`، فيه Redis قديم شغال.

**المفروض يحصل بعده:** بيطلب باسورد sudo مرة واحدة، وبعدها بيطبع 15 مرحلة، وفي الآخر ملخص فيه لينك النظام والمستخدم والباسورد.

**لو محصلش:** شوف [لو السكريبت فشل](#لو-السكريبت-فشل) تحت.

## ٤. شوف الباسوردات

**الأمر:**

```bash
cat ~/erpnext-passwords.txt
```

**المفروض يحصل بعده:** سطرين، `DBPASS` و`ADMINPASS`. التاني هو باسورد الدخول على ERPNext.

## ٥. افتح النظام

**مفيش أمر في الخطوة دي.** افتح <http://localhost:8000> في المتصفح، وادخل بـ`Administrator` والباسورد من الملف.

**المفروض يحصل بعده:** صفحة تسجيل الدخول ظهرت، ودخلت وشفت القائمة الجانبية.

**إزاي تعرف إن الجزء ده نجح:** `http://localhost:8000` بيفتح صفحة دخول ERPNext، وبتدخل عليها بالباسورد من الملف.

## النسخ الاحتياطي على Google Drive

في نهاية التثبيت، قبل الملخص، السكربت يجهّز rclone ويجرب نسخة كاملة. سجّل الدخول مرة واحدة، وأنشئ remote باسم `gdrive` ونوعه Google Drive (`drive`). إعدادات Google OAuth تبقى محليًا في `~/.config/rclone/rclone.conf` فقط، ولا تدخل في GitHub أو المحادثات.

لو client rclone المشترك مرفوض، المثبت يشرح إعداد OAuth client مجاني في Google Cloud Console: مشروع جديد، تفعيل Drive API، consent screen من نوع External بوضع Testing مع إضافة حساب Google المستخدم كـtest user، ثم OAuth client من نوع Desktop. أدخل Client ID والسر داخل rclone config فقط.

في ERPNext افتح **Backup Settings**: القيم الافتراضية التفعيل، 02:30 بتوقيت `Africa/Cairo`، كل 24 ساعة، آخر 7 مجموعات نسخ مكتملة، ومجلد `ERPNext Backups`. عدّل الوقت والمنطقة الزمنية والفاصل والعدد والمجلد من الشاشة. منطقة النسخ مستقلة ولا تغيّر إعداد ERPNext العام. Frappe Scheduler يراجع كل خمس دقائق. بعد رفع كل مجموعة جديدة والتحقق منها، يسجل النجاح ثم ينظف النسخ المكتملة الأقدم من العدد المحدد. فشل الرفع أو التحقق لا يحذف نسخة قديمة. لإعادة إعداد الاتصال بعد التثبيت:

```bash
bash ~/src/erpnext-main/customizations/setup-backup.sh site1.local ~/frappe/frappe-bench
```

السكريبت يضبط `innodb_buffer_pool_size` إلى 25% من الذاكرة (حد أقصى 4096 MB وحد أدنى 256 MB) ويعيد تشغيل MariaDB، من غير تغيير إعدادات durability.

---

## الوصول من بره (Ubuntu مباشر، Tailscale Funnel)

لو عايز تفتح ERPNext من شبكة تانية، نزّل Tailscale على نفس أوبونتو اللي عليه ERPNext وشغّله:

```bash
curl -fsSL https://tailscale.com/install.sh -o /tmp/ts.sh
sudo sh /tmp/ts.sh
rm -f /tmp/ts.sh
sudo tailscale up
```

لو `tailscale up` طبع لينك، افتحه في المتصفح وسجّل بحساب Google المرتبط بـTailscale.

بعدها افتح Funnel للمنفذ 8000:

```bash
sudo tailscale funnel --bg 8000
tailscale funnel status
```

لو Tailscale طلب تفعيل Funnel من لوحة الحساب، وافق هناك ثم أعد أمر Funnel. لو اسم الجهاز في الرابط مش بيتحل عبر DNS، استخدم `tailscale cert` من مجلد مؤقت خارج الريبو:

```bash
TS_CERT_TMP="$(mktemp -d)"
(cd "$TS_CERT_TMP" && sudo tailscale cert my-computer.my-tailnet.ts.net)
sudo rm -rf "$TS_CERT_TMP"
```

بدّل `my-computer.my-tailnet.ts.net` بالاسم الظاهر في رابطك. المجلد المؤقت فيه ملف مفتاح خاص، فامسحه بعد الأمر ولا تنقل الملفات للريبو.

**الأمان والتشغيل:** Funnel يجعل الرابط متاحًا للعامة على الإنترنت. أي حد معه الرابط يقدر يشوف صفحة دخول ERPNext، ولا يحتاج إلى تطبيق Tailscale على الموبايل. الدخول للنظام يتم بيوزر ERPNext وكلمة السر. خلي الكمبيوتر شغال ومتصّل بالإنترنت، واستخدم كلمة سر قوية ولا تشارك الرابط. `--bg` يحفظ الإعداد بعد إعادة التشغيل، لكنه لا يمنع الجهاز من النوم أو قطع النت.

لإيقاف الوصول العام:

```bash
sudo tailscale funnel reset
```

---

## لو السكريبت فشل

السكربت بيقف ويقولك هو في أنهي مرحلة، والأمر اللي فشل، وكود الخروج. أول حاجة تعملها:

**شغّله تاني.**

```bash
bash ~/install-bench-ubuntu.sh
```

هو بيكمّل من مكانه: بيتخطى كل حاجة خلصت (الباسوردات، الـbench، الموقع، التطبيقات) وبيكمل من اللي وقف عنده. أغلب المشاكل بتحل بتشغيل تاني، خصوصًا لو السبب تنزيل اتقطع أو حزمة ما اتنزلتش.

لو وقف تاني في نفس المرحلة، الخطوات اليدوية كلها في [manual.md](manual.md)، بنفس ترقيم المراحل، وشغالة على لينكس زي ما هي.

**إزاي تعرف إن المحطة دي نجحت:** صفحة الدخول بتفتح على `http://localhost:8000`، و`cd ~/frappe/frappe-bench && bench --site site1.local list-apps` بيرجع `frappe` و`erpnext` و`easyorders_bridge`.
