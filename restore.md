# استرجاع نسخة احتياطية

كل الأوامر دي بتتكتب في طرفية الأوبونتو، مش في ويندوز.

## الحالة ١: الداتا لسه على الجهاز القديم

**خطوة ١:** افتح طرفية الأوبونتو على الجهاز القديم واكتب:

```bash
cd ~/frappe/frappe-bench; bench --site site1.local backup --with-files
```

**خطوة ٢:** الأمر هيطبع مسارات تلات ملفات. خُدهم وانقلهم (فلاشة، دروب بوكس، أو Shared Folder).

**خطوة ٣:** روح للحالة ٢.

## الحالة ٢: الملفات معاك خلاص

**خطوة ١:** اعمل فولدر:

```bash
mkdir -p ~/backups
```

**خطوة ٢:** انقل ملف الداتابيز جواه. مثال لو الملف جاي من Shared Folder:

```bash
cp /media/sf_*/20261223_114930-site1_local-database.sql.gz ~/backups/
```

(لو الملفات في مكان تاني بدّل المسار.)

**خطوة ٣:** شغّل السطر ده:

```bash
curl -fsSL https://raw.githubusercontent.com/saifelsheikh300/erpnext-15/main/restore-backup.sh | bash
```

**خطوة ٤:** افتح `http://localhost:8000` واعمل refresh بـ`Ctrl+Shift+R`.

## إزاي تنقل الملفات من ويندوز للأوبونتو

لو مش عارف الملف فين، اكتب `ls /media` و`ls /mnt/c/Users` وابعت النتيجة.

**١) Shared Folder (ويندوز ٧ + VirtualBox):**

- في VirtualBox: إعدادات الـVM ← Shared Folders ← ضيف فولدر من ويندوز، وعلّم **Auto-mount**.
- جوه الأوبونتو: `ls /media`. لو ظهر فولدر اسمه `sf_<اسم الفولدر>` يبقى شغال.
- انسخ:

```bash
mkdir -p ~/backups; cp /media/sf_*/*.sql.gz ~/backups/
```

- لو ظهر `Permission denied`: `sudo usermod -aG vboxsf $USER` وبعدها اعمل خروج ودخول.

**٢) WSL (ويندوز ١٠/١١):**

- ملفات الويندوز ظاهرة على `/mnt/c/Users/<اسمك>/Downloads`.
- انسخ:

```bash
mkdir -p ~/backups; cp /mnt/c/Users/*/Downloads/*.sql.gz ~/backups/
```

**٣) نزّل الملف جوّه أوبونتو نفسه:** من دروب بوكس بالمتصفح، أو:

```bash
wget -O ~/backups/backup.sql.gz "<لينك التحميل>"
```

## لو ظهرت رسالة خطأ

| الرسالة | معناها | تعمل إيه |
| --- | --- | --- |
| مش لاقي أي ملف نسخة احتياطية | مفيش ملف `*-database.sql.gz` في `~/backups` | `ls -l ~/backups`، وتأكد إن الاسم بينتهي بـ`-database.sql.gz` |
| الموقع … مش موجود | السايت لسه ما اتعملش على الجهاز الجديد | `cd ~/frappe/frappe-bench && bench new-site site1.local` وبعدها شغّل السطر تاني |
| الاسترجاع فشل | الملف تالف، أو MariaDB واقفة | `gzip -t ~/backups/*-database.sql.gz` و`sudo systemctl status mariadb --no-pager` |
| مفيش ملف مرفقات | ملفات المرفقات مش معاك | عادي، كمّل، بس الصور والمرفقات مش هترجع |
| مفيش حاجة سامعة على 8000 | الخدمة واقفة | شغّل `fix-services.sh`، وبعدها `sudo systemctl restart erpnext` |

## الملفات التلاتة دي إيه

- `...-database.sql.gz`: الداتابيز، الأصناف والعملاء والفواتير وكل حاجة.
- `...-files.tar`: المرفقات العامة (الصور).
- `...-private-files.tar`: المرفقات الخاصة.

لو معاك ملف الداتابيز بس، السكربت هيشتغل عادي بس المرفقات مش هترجع.

**اتجرب فعلًا:** على أوبونتو ٢٤ في CI (GitHub Actions): سايت حقيقي، ٥ أصناف، نسخة احتياطية، سايت فاضي، استرجاع بالسكربت ده، والأصناف الخمسة رجعت. [شوف الـrun](https://github.com/saifelsheikh300/erpnext-15/actions/runs/51423144850).

**عايز دوسة واحدة من ويندوز؟** فيه ملف جاهز: [restore-click/README.md](restore-click/README.md).
