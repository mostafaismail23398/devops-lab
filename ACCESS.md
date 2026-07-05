# Access & Credentials — DevOps Home Lab

توثيق سريع لكل الـ Ports والـ Credentials المستخدمة في المنظومة.
القيم الفعلية بتتحدد من ملف `.env` (نسخة من `.env.example`) — القيم هنا هي الـ defaults الموجودة في `.env.example`.

⚠️ **لازم تغيّر كل الباسوردات دي قبل أي استخدام حقيقي أو رفع علني**، دي قيم افتراضية للـ lab بس.

## 1. Ports المتاحة من الهوست

| الخدمة | Host Port | Container Port | الرابط | ملاحظات |
|---|---|---|---|---|
| Proxy (Nginx) — نقطة الدخول الرئيسية | `8080` | 80 | http://localhost:8080 | الموقع كامل + `/api` |
| Frontend (مباشر، للتست فقط) | غير مفتوح للهوست | 80 | يتوصله بس عبر الـ proxy | معزول على `net-proxy-front` |
| Backend API (مباشر، للتست فقط) | غير مفتوح للهوست | 3000 | يتوصله بس عبر `/api` من الـ proxy | معزول على `net-proxy-back` |
| MySQL | غير مفتوح للهوست | 3306 | يتوصله بس الـ backend | معزول على `net-back-db` عمدًا |
| Grafana | `3000` | 3000 | http://localhost:3000 | Dashboard المراقبة |
| Prometheus | غير مفتوح للهوست | 9090 | داخلي بس (`net-monitoring`) | افتحه لو حابب تدخل عليه مباشر (شوف تحت) |
| cAdvisor | غير مفتوح للهوست | 8080 | داخلي بس | بيتقرأ من Prometheus |
| mysqld-exporter | غير مفتوح للهوست | 9104 | داخلي بس | بيتقرأ من Prometheus |

> ⚠️ لاحظ إن Grafana شغالة على نفس رقم البورت (3000) اللي الـ backend شغال بيه *جوه* الشبكة — مفيش تعارض لأن الـ backend مش متعمله publish للهوست، بس لو حبيت تفتح البورت بتاعه لأي سبب لازم تغيّره.

### لو عايز تفتح Prometheus مباشرة من المتصفح
ضيف السطر ده تحت service `prometheus` في `docker-compose.yml`:
```yaml
    ports:
      - "9090:9090"
```
وبعدين: http://localhost:9090

## 2. بيانات الدخول (Credentials)

| الخدمة | المتغير في `.env` | القيمة الافتراضية | الاستخدام |
|---|---|---|---|
| MySQL root | `MYSQL_ROOT_PASSWORD` | `ChangeMe_Root123!` | إدارة كاملة للداتابيز |
| MySQL database name | `MYSQL_DATABASE` | `labdb` | اسم الداتابيز اللي بيستخدمها الـ backend |
| MySQL app user | `MYSQL_USER` | `labuser` | المستخدم اللي الـ backend بيتصل بيه |
| MySQL app password | `MYSQL_PASSWORD` | `ChangeMe_User123!` | باسورد المستخدم أعلاه |
| Grafana admin user | `GRAFANA_USER` | `admin` | تسجيل الدخول على Grafana |
| Grafana admin password | `GRAFANA_PASSWORD` | `ChangeMe_Grafana123!` | تسجيل الدخول على Grafana |

## 3. طريقة الدخول على كل خدمة

### الموقع (Frontend عبر Proxy)
```
http://localhost:8080
```

### الـ API مباشرة (اختبار)
```bash
curl http://localhost:8080/api/items
curl -X POST http://localhost:8080/api/items \
  -H "Content-Type: application/json" \
  -d '{"name":"Test Item","description":"from curl"}'
```

### Grafana
```
http://localhost:3000
User:     admin   (أو القيمة في GRAFANA_USER)
Password: القيمة في GRAFANA_PASSWORD
```
Prometheus متضاف تلقائيًا كـ Datasource — من `Connections > Data sources` هتلاقيه شغال من غير ما تعمل حاجة.

### الدخول على MySQL من جوه الكونتينر (للفحص اليدوي)
```bash
docker exec -it lab-mysql mysql -u root -p
# اكتب MYSQL_ROOT_PASSWORD اللي في .env
```
أو بمستخدم التطبيق:
```bash
docker exec -it lab-mysql mysql -u labuser -p labdb
```

## 4. تغيير الباسوردات

1. افتح `.env` (مش `.env.example`)
2. غيّر القيم اللي عايزها
3. لو غيّرت باسورد MySQL بعد ما الـ Volume اتعمل، لازم تعمل reset للـ volume عشان MySQL يقرأ القيم الجديدة:
```bash
docker compose down
docker volume rm devops-lab_mysql-data
docker compose up -d --build
```

---
**تنبيه أمني:** لو المشروع ده هيترفع على GitHub كـ portfolio، تأكد إن ملف `.env` نفسه (مش `.env.example`) مش متضاف — موجود بالفعل جوه `.gitignore`. متنساش كمان توثق في الـ README إن دي default credentials لازم تتغير قبل أي استخدام فعلي.
