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
| `customizations/` | التخصيصات وتطبيقات Frappe، ومنها `easyorders_bridge` لربط متجر EasyOrders |
| `docker-compose.yml` | نسخة v15 جاهزة تشغّل ERPNext كامل على جهازك |
| `install-bench-ubuntu.sh` / `install-bench-macos.sh` | تركيب كل حاجة بأمر واحد: ERPNext + HRMS + easyorders_bridge (لينكس / ماك) |

## المتطلبات

- ويندوز 10 أو 11 (64-bit) أو ماك أو لينكس
- **Docker Desktop** على ويندوز وماك، أو **Docker Engine** على لينكس — كل التفاصيل في `SETUP.md`
- رام: 8 جيجا الحد الأدنى، و16 جيجا مريحة
- مساحة فاضية: 20 جيجا
- أول تشغيل بينزّل حوالي 1.5 جيجا صور، فمحتاج نت كويس

## أسرع طريق

```sh
git clone https://github.com/saifelsheikh300/erpnext.git
cd erpnext
docker compose up -d
```

بعد دقيقتين افتح <http://localhost:8080> — المستخدم `Administrator` والباسورد `admin`.

التفاصيل وكل خطوة في [SETUP.md](SETUP.md).

> الباسوردات اللي في الملف ده (`admin` / `admin`) للتجربة على جهازك بس. أي حاجة حقيقية تتغيّر الأول.

## اختار نظامك

`SETUP.md` فيه تلات مسارات كاملة، كل واحد من أول خطوة لآخر خطوة:

| النظام | محتاج إيه | وقت متوقع |
| --- | --- | --- |
| **ويندوز** | Docker Desktop + WSL2، 8 جيجا رام | 15–25 دقيقة |
| **لينكس** | Docker Engine + compose plugin، sudo | 10–20 دقيقة |
| **ماك** | Docker Desktop (Apple silicon أو Intel) | 15–25 دقيقة |

الأوامر اللي بتختلف بين التلاتة مكتوبة صريح في كل مسار، مش «زي اللي فوق».

## عايز تبص في كود ERPNext نفسه؟

الكود مش منسوخ هنا. بيتب في الـimage وقت البناء من مستودعات Frappe الرسمية. لو عايز تقراه أو تعدّل عليه على جهازك، نزّله بأمرين:

```sh
git clone --branch version-15 https://github.com/frappe/frappe
git clone --branch version-15 https://github.com/frappe/erpnext
```

ودي نسخ للقراءة والتجربة. أي تعديل بيدخل الشغل الحقيقي بيتكتب في app منفصل (شوف `CHANGES.md`)، عشان ما نكسرش القدرة على التحديث.

## المصادر الرسمية

- frappe_docker — <https://github.com/frappe/frappe_docker> (فرع `version-15`)
- صور جاهزة — <https://hub.docker.com/r/frappe/erpnext>
- Frappe Framework — <https://github.com/frappe/frappe>
- ERPNext — <https://github.com/frappe/erpnext>
