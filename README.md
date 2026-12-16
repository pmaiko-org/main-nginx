# main-nginx

Репозиторій із конфігурацією Nginx, SSL-сертифікатами та GitHub Actions Runner для VPS.

## Розташування проєкту

Проєкт на VPS розташований за шляхом:

```text
/home/petya/actions-runner/_work/main-nginx/main-nginx
```

Перейти до каталогу проєкту:

```bash
cd /home/petya/actions-runner/_work/main-nginx/main-nginx
```

---

## SSL-сертифікати Let's Encrypt

### Встановлення Certbot

```bash
sudo apt update
sudo apt install certbot
```

Перевірити встановлену версію:

```bash
certbot --version
```

Сертифікати зберігаються в каталозі:

```text
/etc/letsencrypt/live/
```

Сертифікат для `quizpet.mooo.com`:

```text
/etc/letsencrypt/live/quizpet.mooo.com/fullchain.pem
/etc/letsencrypt/live/quizpet.mooo.com/privkey.pem
```

Не потрібно вручну редагувати, замінювати або копіювати файли з `/etc/letsencrypt/live`.

### Для чого потрібна `.well-known/acme-challenge`

Шлях на VPS:

```text
/home/petya/actions-runner/_work/main-nginx/main-nginx/sites/quizpet/.well-known/acme-challenge
```

Цей каталог використовується для підтвердження володіння доменом під час випуску або оновлення SSL-сертифіката через Certbot у режимі `--webroot`.

Під час запуску Certbot:

```bash
sudo certbot certonly \
  --webroot \
  -w /home/petya/actions-runner/_work/main-nginx/main-nginx/sites/quizpet \
  -d quizpet.mooo.com \
  -d www.quizpet.mooo.com
```

Certbot тимчасово створює перевірочний файл усередині каталогу:

```text
sites/quizpet/.well-known/acme-challenge/<token>
```

Після цього Let's Encrypt намагається отримати цей файл через HTTP:

```text
http://quizpet.mooo.com/.well-known/acme-challenge/<token>
```

Якщо файл доступний, Let's Encrypt підтверджує, що сервер керує доменом, і дозволяє випуск або оновлення сертифіката.

У параметрі `-w` потрібно вказувати кореневий каталог webroot:

```text
/home/petya/actions-runner/_work/main-nginx/main-nginx/sites/quizpet
```

Повний шлях до `.well-known/acme-challenge` вказувати не потрібно — Certbot додає його автоматично.

Certbot запускається на VPS, тому під час отримання сертифіката використовується саме серверний шлях.

Локальний каталог потрібен тому, що він зберігається в Git-репозиторії та потрапляє на сервер під час деплою через GitHub Actions.

Каталог `.well-known/acme-challenge` можна залишати порожнім. Під час оновлення сертифіката Certbot самостійно створює в ньому тимчасові challenge-файли.

### Первинне отримання сертифіката

```bash
cd /home/petya/actions-runner/_work/main-nginx/main-nginx

sudo certbot certonly \
  --webroot \
  -w /home/petya/actions-runner/_work/main-nginx/main-nginx/sites/quizpet \
  -d quizpet.mooo.com \
  -d www.quizpet.mooo.com
```

Краще використовувати абсолютний шлях у параметрі `-w`, щоб команда не залежала від поточного каталогу.

Перед запуском потрібно переконатися, що обидва домени доступні через HTTP на порту `80`:

```text
http://quizpet.mooo.com
http://www.quizpet.mooo.com
```

### Перевірка сертифікатів

```bash
sudo certbot certificates
```

Команда показує:

* назву сертифіката;
* перелік доменів;
* строк дії;
* шлях до сертифіката;
* шлях до приватного ключа.

### Тестове оновлення

```bash
sudo certbot renew \
  --cert-name quizpet.mooo.com \
  --dry-run
```

Успішний результат:

```text
Congratulations, all simulated renewals succeeded
```

Параметр `--dry-run` не замінює поточний сертифікат, а лише перевіряє, чи зможе Certbot автоматично його оновити.

### Реальне оновлення

```bash
sudo certbot renew --cert-name quizpet.mooo.com
```

Certbot оновить сертифікат лише тоді, коли наблизиться дата завершення строку його дії.

Якщо сертифікат ще не потрібно оновлювати, буде показано повідомлення:

```text
Certificate not yet due for renewal
```

Це нормальна поведінка.

Примусове оновлення:

```bash
sudo certbot renew \
  --cert-name quizpet.mooo.com \
  --force-renewal
```

Параметр `--force-renewal` слід використовувати лише за необхідності.

### Перевірка автоматичного оновлення

На VPS файл таймера `/lib/systemd/system/certbot.timer` встановив системний пакет `certbot`. Власника файла можна перевірити командою:

```bash
dpkg -S "$(systemctl show -p FragmentPath --value certbot.timer)"
```

На цьому VPS команда повертає `certbot: /lib/systemd/system/certbot.timer`.

Перевірити наявність системного таймера Certbot:

```bash
systemctl list-timers --all | grep certbot
```

Перевірити стан таймера:

```bash
systemctl status certbot.timer
```

Перевірити, чи ввімкнений таймер:

```bash
systemctl is-enabled certbot.timer
```

### Автоматичне застосування сертифікатів у Nginx

`certbot.timer` запускає перевірку й продовження сертифікатів за розкладом. Після успішного продовження Certbot запускає виконувані скрипти з каталогу `/etc/letsencrypt/renewal-hooks/deploy/`. Додайте туди скрипт, щоб контейнер `main-nginx` перечитував сертифікати з диска.

На VPS виконайте від імені `root`:

```bash
cat > /etc/letsencrypt/renewal-hooks/deploy/reload-main-nginx.sh <<'EOF'
#!/bin/sh
set -eu

docker exec main-nginx nginx -t
docker exec main-nginx nginx -s reload
EOF

chmod +x /etc/letsencrypt/renewal-hooks/deploy/reload-main-nginx.sh
```

Запустіть скрипт вручну, щоб перевірити його та відразу застосувати чинні сертифікати:

```bash
/etc/letsencrypt/renewal-hooks/deploy/reload-main-nginx.sh
```

Скрипт перевіряє конфігурацію та застосовує її без перезапуску контейнера. Перезапускати `certbot.timer` після додавання скрипта не потрібно. Якщо під час планової перевірки Certbot не продовжить жодного сертифіката, скрипт не запуститься.

Перевірте строк дії та серійний номер сертифіката, який Nginx віддає для QuizPet:

```bash
openssl s_client -connect 127.0.0.1:443 -servername quizpet.mooo.com </dev/null 2>/dev/null |
  openssl x509 -noout -dates -serial
```

Порівняйте результат із записом `quizpet.mooo.com` у виводі `certbot certificates`.

### Видалення невикористовуваного сертифіката

Наприклад, якщо сайт `yt-music.mooo.com` більше не працює:

```bash
sudo certbot delete --cert-name yt-music.mooo.com
```

Після видалення повторно перевірити оновлення:

```bash
sudo certbot renew --dry-run
```

Не рекомендується видаляти сертифікати вручну з каталогу `/etc/letsencrypt/live`.

---

## Перезапуск Nginx

### Nginx у Docker

Переглянути запущені контейнери:

```bash
docker ps
```

Переглянути також зупинені контейнери:

```bash
docker ps -a
```

Перезапустити контейнер за ID:

```bash
docker restart <container_id>
```

Приклад:

```bash
docker restart a1b2c3d4e5f6
```

Можна використовувати скорочений ID, якщо він унікальний:

```bash
docker restart a1b2c3
```

Перезапустити контейнер із тайм-аутом 10 секунд:

```bash
docker restart -t 10 <container_id>
```

Перезапустити Nginx через Docker Compose:

```bash
cd /home/petya/actions-runner/_work/main-nginx/main-nginx
docker compose restart nginx
```

Перечитати конфігурацію Nginx без повного перезапуску контейнера:

```bash
docker compose exec nginx nginx -s reload
```

Перевірити конфігурацію всередині контейнера:

```bash
docker compose exec nginx nginx -t
```

Рекомендована послідовність:

```bash
docker compose exec nginx nginx -t &&
docker compose exec nginx nginx -s reload
```

Якщо команда виконується в CI або без інтерактивного термінала:

```bash
docker compose exec -T nginx nginx -t &&
docker compose exec -T nginx nginx -s reload
```

Переглянути логи контейнера:

```bash
docker compose logs nginx
```

Стежити за логами в реальному часі:

```bash
docker compose logs -f nginx
```

### Nginx як системний сервіс

Якщо Nginx встановлений безпосередньо на VPS:

```bash
sudo nginx -t
sudo systemctl reload nginx
```

Перевірити стан:

```bash
sudo systemctl status nginx
```

Переглянути логи:

```bash
sudo journalctl -u nginx -n 100 --no-pager
```

---

## GitHub Actions Runner

Файл systemd-сервісу:

```text
/etc/systemd/system/github-runner.service
```

Відкрити файл:

```bash
sudo nano /etc/systemd/system/github-runner.service
```

Конфігурація:

```ini
[Unit]
Description=GitHub Actions Runner
After=network.target

[Service]
Type=simple
User=petya
WorkingDirectory=/home/petya/actions-runner
ExecStart=/home/petya/actions-runner/run.sh
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

Сервіс:

* запускає GitHub Actions Runner;
* працює від користувача `petya`;
* використовує каталог `/home/petya/actions-runner`;
* запускається через `run.sh`;
* автоматично перезапускається після збою;
* очікує 10 секунд перед повторним запуском;
* може автоматично запускатися разом із системою.

Сам сервіс не є cron-задачею. Він постійно працює та очікує завдання від GitHub Actions.

### Застосування змін

Після редагування файлу:

```bash
sudo systemctl daemon-reload
sudo systemctl restart github-runner.service
```

### Перевірка стану

```bash
sudo systemctl status github-runner.service
```

### Перегляд логів

```bash
sudo journalctl \
  -u github-runner.service \
  -n 100 \
  --no-pager
```

Стежити за логами в реальному часі:

```bash
sudo journalctl -u github-runner.service -f
```

### Автозапуск

Увімкнути автозапуск:

```bash
sudo systemctl enable github-runner.service
```

Перевірити автозапуск:

```bash
sudo systemctl is-enabled github-runner.service
```

Вимкнути автозапуск:

```bash
sudo systemctl disable github-runner.service
```

---

## HTTP/3

Матеріали:

* Cloudflare:
  https://blog.cloudflare.com/experiment-with-http-3-using-nginx-and-quiche/

* quiche:
  https://github.com/cloudflare/quiche

Перевірка підтримки HTTP/3:

```text
https://http3check.net/
```

Перевірити через `curl`:

```bash
curl -I --http3 https://quizpet.mooo.com
```

Для виконання цієї команди встановлена версія `curl` повинна підтримувати HTTP/3.

Перевірити версію та доступні можливості:

```bash
curl --version
```

---

## Швидка перевірка після змін

Перейти до каталогу проєкту:

```bash
cd /home/petya/actions-runner/_work/main-nginx/main-nginx
```

Перевірити сертифікати:

```bash
sudo certbot certificates
```

Перевірити можливість автоматичного оновлення:

```bash
sudo certbot renew \
  --cert-name quizpet.mooo.com \
  --dry-run
```

Перевірити конфігурацію Nginx:

```bash
docker compose exec nginx nginx -t
```

Перечитати конфігурацію:

```bash
docker compose exec nginx nginx -s reload
```

Або повністю перезапустити контейнер:

```bash
docker compose restart nginx
```

Перевірити контейнери:

```bash
docker ps
```

Перевірити HTTPS:

```bash
curl -I https://quizpet.mooo.com
```

Перевірити HTTP:

```bash
curl -I http://quizpet.mooo.com
```

Перевірити HTTP/3:

```bash
curl -I --http3 https://quizpet.mooo.com
```

## SigNoz

Звичайний `make build` перезапускає Compose-проєкт з Nginx і контейнером
`signoz/signoz-standalone`. Після деплою інтерфейс доступний на
[quizpet.mooo.com/signoz/](https://quizpet.mooo.com/signoz/).
Створіть першого адміністратора на цій сторінці одразу після деплою.
Перший зареєстрований користувач отримує права адміністратора.

Порт приймання телеметрії опублікований лише на loopback. Вибраний
[образ](https://github.com/SigNoz/foundry/tree/main/docs/standalone)
потребує `privileged: true` для systemd. Образ збирається з
`signoz/signoz-standalone:v0.0.4` і бінарного файла ClickHouse 25.12.5
з офіційного образу ClickHouse. Ця версія потрібна для
[міграцій SigNoz](https://signoz.io/docs/operate/migration/upgrade-0-131/).

Контейнер обмежено **0.5 CPU і 1 GiB RAM** без додаткового swap. Це
обмеження для пробного запуску на VPS з 2 GiB RAM. [Офіційний Docker-гайд
SigNoz](https://signoz.io/docs/install/docker/) вказує принаймні 4 GB для
Docker. За меншого ліміту SigNoz може не пройти запуск. Пул фонових завдань
ClickHouse обмежено 16 потоками в `observability/clickhouse-resources.xml`.

Дані ClickHouse, Keeper і SQLite зберігаються у звичайних Docker-томах.
Для логів Quizpet у **Settings → Workspace → Retention Controls** вибрано
**1 день**. Це налаштування зберігається у SigNoz. Для нової інсталяції
встановіть його окремо. Зміна строку зберігання логів не змінює налаштувань
трейсів або метрик. TTL не обмежує розмір тома у байтах. Деталі є в
[документації SigNoz](https://signoz.io/docs/userguide/retention-period/).

Для Docker-логів діє ротація з двома файлами по 5 MB, для внутрішнього
журналу в RAM — ліміт 24 MiB. Стан дивіться через `make ps`, внутрішні
логи — через `docker exec main-signoz journalctl -n 100`.


### Метрики та журнали інфраструктури

`main-otelcol` збирає метрики VPS і Docker. Docker-мітки
`observability.logs=true` та `observability.metrics` вмикають збір для
відповідних контейнерів. Це дозволяє знаходити Nginx, Redis і PostgreSQL
за мітками, які задають їхні Compose-проєкти. Колектор читає назву
VPS через `uts: host` і системний детектор. У **Infrastructure → Hosts**
перевірте `host.name`, `os.type` та середовище `production` після двох циклів
збору. Старі записи без назви залишаться у вибраному часовому діапазоні.

Для контейнерів `p-quizpet-*` поле `service.name` збігається з назвою
застосунку в APM. Початкова назва міститься в `container.name`.
У **Logs Explorer** фільтр `service.name = 'quizpet-nginx'` показує
запити до внутрішнього проксі. Зовнішній проксі пише HTTP 4xx і 5xx
для Quizpet. Час запиту в `duration_ms` вимірюється в мілісекундах,
а `upstream` містить час відповіді кожної спроби в секундах.
Для контейнерів із міткою `observability.logs=true` колектор передає
текст із `stdout` та `stderr`. Поле `log.iostream` дозволяє розділити
потоки. Рівень визначається за текстом і HTTP-статусом. Рядки стеку
Node.js з `at` об’єднуються в межах одного потоку до 128 рядків або
64 KiB з очікуванням до секунди. Порожні рядки, успішні перевірки
доступності та повідомлення про помилки експорту самого колектора
відфільтровуються. Внутрішній журнал systemd у `main-signoz` лишається
локальним.

Під час першого запуску читається поточний `*-json.log` кожного контейнера.
Записи старші за 24 години відкидаються. Архіви ротації не імпортуються.
Том `otelcol-offsets` зберігає позиції читання між запусками. Видалення
цього тому може призвести до повторного імпорту. Для перевірки порівняйте
`docker logs --since 5m p-quizpet-backend` з фільтром
`service.name = 'quizpet-backend'` у Logs Explorer.

Перед експортом колектор маскує типові секрети в заголовках, JSON,
URL і рядках підключення, адреси електронної пошти та параметри SQL.
Довільний текст може містити дані в інших форматах. Не записуйте
секрети в застосунках. Вихідні файли Docker не змінюються.
Запускайте `make check-telemetry` з Docker для перевірки синтаксису
колектора.

Nginx автоматично зберігає до семи коротких сегментів із малих латинських
літер, дефісів та підкреслень, а також версії на зразок v2. Від першого
числового ID, UUID чи іншого нерозпізнаного сегмента решта шляху стає
/:id. Короткі текстові ідентифікатори можуть виглядати як назви маршрутів.
Параметри запиту не входять до шаблону.

Колектор використовує мережу хоста, щоб звертатися до внутрішніх IP,
які повертає Docker. Він не відкриває портів. OTLP HTTP SigNoz додатково
доступний на `127.0.0.1:4318` для колектора. Сервіси в
`shared_network` надсилають дані за адресою `main-signoz:4318`.
Ліміт колектора — 0.15 CPU, 128 MiB RAM і два Docker-логи по 5 MB.
Docker-сокет потрібен для пошуку контейнерів і метрик Docker.

`make build` перевіряє конфігурацію колектора перед зупинкою поточних
контейнерів. Окремо цю перевірку запускає `make check-telemetry`.
Після запуску для перевірки надходження даних відкрийте **Metrics →
Summary** і знайдіть `system.cpu.time`, `system.memory.usage`,
`system.filesystem.usage` та `container.cpu.usage.total`. Метрики
збираються раз на хвилину. Якщо вони відсутні, перевірте стан і журнал
колектора на VPS:

```sh
docker inspect main-otelcol --format '{{.State.Status}} oom={{.State.OOMKilled}} restarts={{.RestartCount}}'
docker logs --since 10m --tail 80 main-otelcol
```

Для PostgreSQL вкажіть `OTEL_POSTGRES_MONITOR_PASSWORD` у production
`.env`. Ім’я ролі береться з мітки `observability.postgresql.username`
у Compose-проєкті бази даних.
