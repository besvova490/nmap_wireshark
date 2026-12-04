# 🕵️ Практична робота: OSINT-розвідка за допомогою `Amass`, `Shodan` та `Sherlock`

Ціль розвідки: компанія **SoftServe** (домен `softserveinc.com`, нікнейм `softserve`).

## 🎯 Мета

Навчитися збирати інформацію з відкритих джерел (OSINT):

- знаходити піддомени, IP-адреси та автономні системи (ASN) організації (**Amass**);
- шукати відкриті порти й сервіси на хостах через пошукову систему для пристроїв (**Shodan**);
- шукати акаунти з певним нікнеймом у соцмережах та на інших сайтах (**Sherlock**).

---

## ⚙️ Середовище

| Інструмент | Де запускався | Версія / примітка |
|------------|---------------|-------------------|
| Amass | Kali Linux (VirtualBox) | OWASP Amass **v5.1.1** |
| Shodan CLI | macOS, термінал | ініціалізовано власним API-ключем (`shodan init <api_key>`) |
| Sherlock | macOS, термінал | пошук нікнейму `softserve` |

---

## 1. Amass: піддомени та інфраструктура `softserveinc.com`

Amass збирає дані про домен з DNS, сертифікатів SSL/TLS, вебархівів і зовнішніх сервісів, а потім будує карту зовнішньої інфраструктури організації.

### Крок 1. Енумерація піддоменів

```bash
amass enum -d softserveinc.com
```

У **Amass v5** команда `enum` лише збирає дані у внутрішню базу (граф), а результати показує окрема підкоманда `amass subs`. Вона замінює `amass db -show` з v3/v4. Тому результати переглядались так:

```bash
amass subs -names -ip -d softserveinc.com
```

`-names` показує знайдені імена, `-ip` додає до кожного імені IP-адресу. Частина результату:

| Піддомен | IP |
|----------|----|
| `www.softserveinc.com` | `45.60.65.61` |
| `app.softserveinc.com` | `45.60.63.61` |
| `career.softserveinc.com` | `45.60.63.61` |
| `search.softserveinc.com` | `45.60.65.61` |
| `metrics.softserveinc.com` | `45.60.72.61` |
| `mail.softserveinc.com` | `195.160.232.17` |
| `mail2.softserveinc.com` | `195.160.232.35` |
| `mail3.softserveinc.com` | `52.33.140.131` |
| `ftp.softserveinc.com` | `195.160.234.111` |
| `beta.softserveinc.com` | `195.160.232.105` |
| `career-stage.softserveinc.com` | `195.160.232.107` |
| `svnnew.softserveinc.com` | `195.160.232.93` |
| `lv-uc-edge1.softserveinc.com` | `195.160.232.50` |
| `fra-uc-edge2.softserveinc.com` | `195.160.234.133` |
| `ums.softserveinc.com` | `195.160.234.174` |
| `esign.softserveinc.com` | `91.208.194.16` |
| `demo.softserveinc.com` | `54.194.41.141` |
| `app-prod-cws-opti.softserveinc.com` | `20.118.56.16` |
| `app-dr-cws-opti.softserveinc.com` | `20.119.155.3` |
| `www.career.softserveinc.com` | `20.84.205.23` |
| `ns2.softserveinc.com` | `52.33.140.131` |
| `softserveinc.com` | `2a01:111:f403:ca04::c` (IPv6) |

![amass subs -names -ip](osint/screenshots/01_amass_subs_ip.png)

Що видно з назв піддоменів:

- поштова інфраструктура: `mail`, `mail2`, `mail3`;
- тестові й допоміжні середовища: `beta`, `demo`, `career-stage`, `app-dr-*` (disaster recovery);
- старі або чутливі сервіси, цікаві для атакувальника: `ftp`, `svnnew` (Subversion), `esign`;
- edge-вузли за містами: `lv-uc-edge1` (Львів), `fra-uc-edge2` (Франкфурт).

### Крок 2. Зведення за автономними системами

```bash
amass subs -summary -d softserveinc.com
```

Результат: **52 names discovered**. Розподіл за ASN:

| ASN | Власник | Мережі | Піддоменів |
|-----|---------|--------|------------|
| AS19551 | INCAPSULA (Imperva WAF/CDN) | `45.60.65.0/24`, `45.60.63.0/24`, `45.60.72.0/24` | 8 + 4 + 1 |
| AS28776 | **SOFTSERVE-AS** (власна мережа) | `195.160.232.0/24`, `195.160.234.0/24`, `195.160.235.0/24`, `195.160.232.0/22`, `149.7.27.0/24` | 10 + 6 + 1 + 6 + 1 |
| AS8075 | Microsoft (Azure) | `20.64.0.0/10`, `98.64.0.0/14`, `20.192.0.0/10`, `2a01:111:f000::/36`, `2603:1000::/25` | 4 + 1 + 1 + 1 + 1 |
| AS16509 | Amazon (AWS) | `54.194.0.0/16`, `52.32.0.0/14`, `63.188.0.0/14` | 1 + 2 + 1 |
| AS398101 | GoDaddy | `70.32.96.0/20` | 1 |
| AS24940 | Hetzner | `168.119.0.0/16` | 1 |
| AS47900 | AMSOFT | `91.208.194.0/24` | 1 |

![amass subs -summary](osint/screenshots/02_amass_summary.png)

Інфраструктура SoftServe гібридна. Публічні сайти (`www`, `app`, `career`) працюють за WAF/CDN **Imperva Incapsula**. Внутрішні сервіси (пошта, FTP, SVN, edge-вузли) розміщені у власній автономній системі **AS28776**. Частина застосунків працює у хмарах Azure та AWS.

> Інші команди з інструкції (`amass enum -passive -src`, `amass intel -org`, `amass intel -whois`, `amass track`) у v5 або перенесені в окремі підкоманди, або працюють довго. Скріншотами зафіксовано результати `amass subs`, які зведено вище.

---

## 2. Shodan: відкриті порти та сервіси

Shodan — пошукова система для пристроїв, підключених до інтернету. Вона постійно сканує мережу і зберігає банери сервісів, тому інформацію про порти можна отримати **пасивно**, не скануючи ціль самостійно.

### Крок 1. Ініціалізація та фільтри

```bash
shodan init <api_key>
shodan stats http.html:Apache google.com
```

Запит шукає хости, що відповідають на `google.com`, з рядком `Apache` в HTML. `stats` показує агрегати за країнами й організаціями. Топ організацій: Amazon Technologies Inc. (76), Amazon.com Inc. (60), OVH SAS (39), Hetzner Online GmbH (34), Amazon Data Services Northern Virginia (30), DigitalOcean (28), Microsoft (23), Google LLC (15). Отже, переважна більшість таких хостів не належить Google: це сторонні сервери в хмарах.

### Крок 2. IP-адреса `softserveinc.com`

```bash
ping -c 2 softserveinc.com
```

```
PING softserveinc.com (45.60.63.61): 56 data bytes
64 bytes from 45.60.63.61: icmp_seq=0 ttl=52 time=114.250 ms
64 bytes from 45.60.63.61: icmp_seq=1 ttl=52 time=113.996 ms
2 packets transmitted, 2 packets received, 0.0% packet loss
```

Адреса `45.60.63.61` належить мережі Incapsula (AS19551), що збігається з результатом Amass.

### Крок 3. Порти конкретного хоста

```bash
shodan stats --facets port net:45.60.63.61
```

| Порт | Типовий сервіс |
|------|----------------|
| 25 | SMTP |
| 80 | HTTP |
| 81, 83, 84, 88 | альтернативні HTTP-порти |
| 135 | MS RPC |
| 389 | LDAP |
| 443 | HTTPS |
| 444 | альтернативний HTTPS |

### Крок 4. Порти в підмережі `/24`

```bash
shodan stats --facets port net:45.60.63.61/24
```

| Порт | Кількість хостів |
|------|------------------|
| 9000 | 154 |
| 3460 | 150 |
| 3001 | 149 |
| 2404 | 148 |
| 80 | 117 |
| 443 | 116 |
| 20000 | 113 |
| 8098 | 112 |
| 3000 | 111 |
| 50000 | 97 |

![shodan stats](osint/screenshots/03_shodan_stats.png)

![shodan stats для /24](osint/screenshots/04_shodan_subnet.png)

На кожній адресі підмережі «відкрито» майже однаковий набір нестандартних портів. Це ознака **reverse-proxy WAF/CDN** (Incapsula приймає з'єднання на багатьох портах для всіх клієнтів), а не реальних сервісів SoftServe. Тому результати Shodan для хостів за CDN треба перевіряти. Реальні сервіси компанії варто шукати в її власній мережі AS28776 (`195.160.232.0/22`), яку знайшов Amass.

---

## 3. Sherlock: пошук акаунтів за нікнеймом

Sherlock перевіряє сотні сайтів на наявність користувача з заданим нікнеймом.

### Крок 1. Пошук з виведенням усіх результатів

```bash
sherlock softserve --print-all
```

`--print-all` показує і знайдені (`[+]`), і не знайдені (`[-]`) сайти. Деякі сайти відповіли `Blocked by bot detection (proxy may help)` (1337x, Avizo, BOOTH), а ResearchGate відповів `Illegal Username Format For This Site!`. Підсумок: **`Search completed with 89 results`**.

![sherlock --print-all, початок](osint/screenshots/05_sherlock_print_all_1.png)

![sherlock --print-all, кінець](osint/screenshots/06_sherlock_print_all_2.png)

### Крок 2. Експорт у CSV

```bash
sherlock softserve --csv
```

Створено файл [`osint/sherlock_softserve.csv`](osint/sherlock_softserve.csv) з колонками `username, name, url_main, url_user, exists, http_status, response_time_s`. У ньому 89 сайтів зі статусом `Claimed`. Деякі з них за категоріями:

| Категорія | Сайти |
|-----------|-------|
| Розробка / IT | GitHub, Docker Hub, Hugging Face, Replit, Codecademy, HackerNews, Pastebin, VirusTotal, habr, Arduino Forum |
| Соцмережі | YouTube, TikTok, Pinterest, Bluesky, mastodon.social, Snapchat, Clubhouse, Discord, Myspace, Tellonym |
| Блоги / контент | Medium, Substack, WordPress, Disqus, Flipboard, note |
| Дизайн / креатив | Behance, Dribbble, Sketchfab, Giphy, Tenor, Imgur, Redbubble, ThemeForest, Audiojungle |
| Музика / відео | SoundCloud, Bandcamp, MixCloud, Vimeo, Rumble, Kick |
| Ігри | Steam (User/Group), Chess, Xbox Gamertag, osu!, itch.io, Star Citizen |
| Інше | Patreon, Ko-fi, Gumroad, Freelancer, Strava, Duolingo, Venmo |

Не всі збіги надійні:

- **Dribbble** повернув HTTP `404`, а **Venmo** `403`. Sherlock позначив їх як `Claimed`, але це, ймовірно, **хибнопозитивні** результати;
- нікнейм `softserve` загальний: «soft serve» — це ще й м'яке морозиво. Більшість знайдених акаунтів, найімовірніше, **не належить компанії**. Кожен профіль треба перевіряти вручну (опис, посилання на `softserveinc.com`, логотип).

---

## 📌 Підсумкова таблиця

| Інструмент | Команда | Що отримано |
|------------|---------|-------------|
| Amass | `amass subs -names -ip -d softserveinc.com` | піддомени та їхні IP (mail, ftp, svn, beta, demo, edge-вузли…) |
| Amass | `amass subs -summary -d softserveinc.com` | 52 імені, 7 ASN, зокрема власна AS28776 SOFTSERVE-AS |
| Shodan | `shodan stats http.html:Apache google.com` | розподіл хостів за країнами й організаціями |
| Shodan | `shodan stats --facets port net:45.60.63.61` | порти 25, 80, 81, 83, 84, 88, 135, 389, 443, 444 |
| Shodan | `shodan stats --facets port net:45.60.63.61/24` | типові порти CDN-підмережі (9000, 3460, 3001, 2404…) |
| Sherlock | `sherlock softserve --print-all` / `--csv` | 89 сайтів з нікнеймом `softserve` |

## 🧾 Висновки

1. **Amass** дає найбільше інформації про зовнішню інфраструктуру: 52 піддомени, IP та ASN. Видно, що основні сайти працюють за Imperva Incapsula, а пошта, FTP, SVN, edge-вузли та тестові середовища (`beta`, `demo`, `career-stage`) розміщені у власній мережі SoftServe AS28776. Такі «другорядні» піддомени зазвичай захищені гірше, ніж основний сайт.
2. **Shodan** дозволяє дізнатися про порти й сервіси без жодного пакета до цілі, тобто повністю пасивно. Але для адрес за CDN/WAF результат відображає проксі-провайдера, а не саму компанію, тому дані Shodan варто поєднувати з результатами Amass.
3. **Sherlock** швидко перевіряє сотні сайтів, але для загального нікнейму дає багато збігів, які не стосуються цілі, а також хибнопозитивні результати (404/403). Результати потребують ручної перевірки.
4. Усі три інструменти доповнюють один одного: Amass знаходить домени та IP, Shodan показує сервіси на цих IP, а Sherlock знаходить людей і бренди в соцмережах. Разом це дає досить повну картину «поверхні атаки» організації лише з відкритих джерел.
