# DevOps Full-Stack Home Lab on Docker

منظومة Web متكاملة (Front-End + Back-End + Database + Reverse Proxy + Monitoring)
مبنية بالكامل على Docker / Docker Compose، بتوضح مهارات عملية في: عزل الشبكات،
التخزين الدائم، الـ Healthchecks، الـ Resource Limits، الـ Restart Policies،
الـ Logging Strategy، ومراقبة النظام بـ Prometheus/Grafana/cAdvisor.

## 1. Architecture

```
                                   Host: 8080 / 3000
                                         │
                                   ┌─────▼─────┐
                                   │   proxy   │  (nginx)
                                   │  net-edge │
                                   └──┬─────┬──┘
                     net-proxy-front  │     │  net-proxy-back
                            ┌─────────▼┐   ┌▼──────────┐
                            │ frontend │   │  backend   │
                            │ (nginx)  │   │ (Node.js)  │
                            └──────────┘   └─────┬──────┘
                                        net-back-db│
                                            ┌──────▼──────┐
                                            │    mysql    │
                                            └──────┬──────┘
                                        net-back-db│
                                            ┌──────▼──────────┐
                                            │ mysqld-exporter  │
                                            └──────┬───────────┘
                                       net-monitoring│
                        ┌────────────┬──────────────┼───────────┐
                        │            │              │           │
                   ┌────▼───┐   ┌────▼─────┐   ┌────▼────┐  (backend & proxy
                   │cadvisor│   │prometheus│   │ grafana │   also join
                   └────────┘   └──────────┘   └─────────┘   net-monitoring
                                                               for scraping)
```

## 2. عزل الشبكات (Network Segmentation)

| Network | الأعضاء | الغرض |
|---|---|---|
| `net-edge` | proxy | المنفذ الوحيد اللي متاح للخارج عبر الهوست |
| `net-proxy-front` | proxy, frontend | توجيه `/` |
| `net-proxy-back` | proxy, backend | توجيه `/api` |
| `net-back-db` | backend, mysql, mysqld-exporter | الباك اند بس هو اللي يقدر يوصل للداتابيز |
| `net-monitoring` | prometheus, cadvisor, grafana, backend, mysqld-exporter, proxy | جمع الـ metrics فقط |

الفكرة: **الـ frontend لا يقدر يوصل للداتابيز نهائيًا**، و**الداتابيز مش متاحة إلا للباك اند والـ exporter بتاعها**. كل خدمة على الشبكات اللي بتحتاجها بس.

## 3. التخزين الدائم (Persistent Storage)

- `mysql-data`: Volume لبيانات MySQL، تفضل موجودة حتى لو الكونتينر اتشال.
- `prometheus-data` / `grafana-data`: عشان الـ metrics history والـ dashboards متضيعش عند إعادة التشغيل.
- `db/init.sql` بيتنفذ أوتوماتيك أول مرة بس (عبر `docker-entrypoint-initdb.d`) لإنشاء الجدول الأولي وبيانات تجريبية.

## 4. Healthchecks

كل خدمة ليها healthcheck مخصص:
- **mysql**: `mysqladmin ping`
- **backend**: `curl /health` بيتأكد من الاتصال الفعلي بالداتابيز (`SELECT 1`)
- **frontend**: `curl /`
- **proxy**: `wget --spider /`
- **cadvisor / prometheus / grafana**: endpoints الصحة الخاصة بكل أداة (`/healthz`, `/-/healthy`, `/api/health`)

شغّل: `docker compose ps` هتشوف عمود `STATUS` بيوضح `healthy` / `unhealthy`.

## 5. Resource Limits — وليه كده

| الخدمة | CPU limit | Memory limit | السبب |
|---|---|---|---|
| mysql | 1.0 | 512M | أكتر خدمة محتاجة موارد (InnoDB buffer pool + queries) |
| backend | 0.5 | 256M | Node.js event loop، مش محتاج موارد كبيرة في لاب صغير |
| frontend | 0.25 | 128M | ملفات static بس، خفيفة جدًا |
| proxy | 0.5 | 128M | بيعالج كل الترافيك الداخل، محتاج هامش أكبر من الـ frontend |
| prometheus | 0.5 | 256M | تخزين ومعالجة time-series data |
| grafana | 0.3 | 256M | rendering للداشبوردات |
| cadvisor | 0.3 | 128M | بيجمع metrics من كل الكونتينرات، بسيط نسبيًا |
| mysqld-exporter | 0.2 | 64M | مجرد جسر بين MySQL و Prometheus |

الهدف: منع أي خدمة واحدة من ابتلاع موارد الجهاز كله (خصوصًا في home lab بموارد محدودة).

## 6. Restart Policies — وليه لكل واحدة

| الخدمة | Policy | السبب |
|---|---|---|
| mysql | `unless-stopped` | تفضل شغالة تلقائيًا بعد كرش/ريبووت، لكن لو الادمن وقفها يدوي تفضل واقفة لحد ما هو يقرر |
| mysqld-exporter | `unless-stopped` | تابعة لحياة الداتابيز، بس مش critical تفضل تحاول لانهاية |
| backend | `on-failure:5` | لو فيه bug بيعمل crash loop، بعد 5 محاولات نوقف ونحقق بدل ما نستهلك موارد بلا فايدة |
| frontend | `unless-stopped` | خدمة static خفيفة، الرجوع التلقائي كافي وآمن |
| proxy | `always` | نقطة الدخول الوحيدة للنظام، لازم تكون شغالة دايمًا حتى بعد إيقاف يدوي بالغلط |
| prometheus/grafana/cadvisor | `unless-stopped` | أدوات مراقبة، مش جزء من الـ critical path للتطبيق نفسه |

### اختبار عملي (Chaos test)
```bash
./scripts/crash-test.sh lab-backend
./scripts/crash-test.sh lab-mysql
```
السكريبت بيعمل `docker kill -9` على الكونتينر ويراقب `docker ps` كل ثانيتين لمدة 30 ثانية عشان تشوف بعينك سلوك الـ restart policy، وبيطبع اللوجز بعد الحدث.

## 7. Log Drivers — وليه لكل خدمة

كل الخدمات بتستخدم `json-file` (متاح دايمًا بدون أدوات خارجية) لكن بحجم rotation مختلف حسب طبيعة الخدمة:

| الخدمة | max-size | max-file | السبب |
|---|---|---|---|
| proxy | 20m | 5 | بيسجل كل request (access + error logs) — أعلى حجم متوقع |
| mysql | 10m | 3 | لوجز الاستعلامات والأخطاء مهمة لكن أقل حجمًا من الترافيك HTTP |
| backend | 10m | 5 | لوجز الأخطاء وتتبع الـ API calls |
| frontend / mysqld-exporter / cadvisor / grafana | 5m | 2 | لوجز بسيطة، مفيش داعي لمساحة كبيرة |

الهدف: منع اللوجز من ملء الديسك مع الاحتفاظ بتاريخ كافي للتحقيق عند حدوث مشكلة.

## 8. Monitoring Stack

- **cAdvisor**: بيجمع resource usage (CPU/RAM/Network/Disk) لكل كونتينر.
- **mysqld-exporter**: بيحول MySQL internals (connections, queries, slow queries) لـ metrics.
- **Backend app metrics**: مضاف عبر `prom-client` — بيعرض `/metrics` فيها `http_requests_total` (عدد الطلبات + الأخطاء حسب status code) + default Node.js metrics (memory, event loop, GC).
- **Prometheus**: بيجمع كل الـ metrics من `cadvisor` + `backend` + `mysqld-exporter`.
- **Grafana**: متوصل تلقائيًا بـ Prometheus كـ Datasource (provisioning)، جاهز تعمل عليه Dashboards لمراقبة:
  - استهلاك الموارد لكل container (من cAdvisor)
  - عدد الطلبات والأخطاء (من backend metrics)
  - أداء وحالة MySQL (من mysqld-exporter)

## 9. طريقة التشغيل

```bash
cp .env.example .env      # عدّل الباسوردات
docker compose up -d --build
docker compose ps
```

- الموقع: http://localhost:8080
- API مباشرة (للتست): http://localhost:8080/api/items
- Grafana: http://localhost:3000 (admin / القيمة في .env)
- Prometheus: داخلي على net-monitoring (ممكن تعمله port map لو عايز توصله من برة)

## 10. الخطوات الجاية (لو حابب تطورها أكتر)

- إضافة HTTPS (Let's Encrypt / self-signed) على الـ proxy.
- HA للـ proxy عبر Keepalived + نسختين nginx (VIP).
- ربط AWX/Ansible لإدارة الديبلوي بدل docker compose يدوي.
- ربط CheckMK لمراقبة الـ hosts نفسها (مش بس الكونتينرات).

---
*هذا المشروع جزء من home lab شخصي لبناء خبرة عملية في DevOps (Docker, networking, IaC, monitoring) — جاهز يترفع على GitHub كـ portfolio project أو يتقدّم كعينة عمل (Upwork).*
