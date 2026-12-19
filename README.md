# ERPNext v15 — نسختنا

ريبو خاص فيه طريقة تشغيل ERPNext v15 على جهازك، والتعديلات اللي بنعملها فوق كود Frappe / ERPNext.

## إيه ده بالظبط

مش نسخة كاملة من كود ERPNext. الأساس هنا هو **frappe_docker**، وهو الطريق الرسمي من فريق Frappe لتشغيل النظام في Docker. والتعديلات بتاعتنا بتتعمل كـ **app منفصل** اسمه `erpnext_custom` بيتحط فوق ERPNext، مش تعديل في قلب الكود.

ليه كده:

| الطريق | المشكلة |
| --- | --- |
| ننسخ كود ERPNext كله في ريبو ونعدّل فيه | أي تحديث من Frappe بيبقى تعذيب، وكل تعديل بيروح مع أول merge |
| نستخدم frappe_docker + app بتاعنا | التحديث بيبقى سحب نسخة جديدة، وتعديلاتنا عايشة لوحدها |

كود ERPNext نفسه بيتب في `apps/` جوّه الـimage وقت البناء، من مستودعات Frappe الرسمية.

## الملفات

| الملف | إيه فيه |
| --- | --- |
| `SETUP.md` | الخطوات كاملة، أمر واحد في كل خطوة |
| `CHANGES.md` | التعديلات اللي بنعملها فوق كودهم وحالتها |
| `docker-compose.yml` | نسخة v15 جاهزة تشغّل ERPNext كامل على جهازك |

## المتطلبات

- ويندوز 10 أو 11 (64-bit) أو ماك أو لينكس
- **Docker Desktop** — فيه WSL2 على ويندوز
- رام: 8 جيجا الحد الأدنى، و16 جيجا مريحة
- مساحة فاضية: 20 جيجا
- أول تشغيل بينزّل حوالي 1 جيجا صور، فمحتاج نت كويس

## أسرع طريق

```sh
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
docker compose up -d
```

بعد دقيقتين افتح <http://localhost:8080> — المستخدم `Administrator` والباسورد `admin`.

التفاصيل وكل خطوة في [SETUP.md](SETUP.md).

> الباسوردات اللي في الملف ده (`admin` / `admin`) للتجربة على جهازك بس. أي حاجة حقيقية تتغيّر الأول.

## المصادر الرسمية

- frappe_docker — <https://github.com/frappe/frappe_docker> (فرع `version-15`)
- صور جاهزة — <https://hub.docker.com/r/frappe/erpnext>
- Frappe Framework — <https://github.com/frappe/frappe>
- ERPNext — <https://github.com/frappe/erpnext>
