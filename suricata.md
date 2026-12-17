# 🛡️ Практична робота: Детекція атак у Suricata (IDS)

Виконання лабораторної [Лаб_Детекція_атак_у_Suricata.md](https://github.com/dimdimuzun/CSA-cybersploit-cybersploit_vylnerabilities.md/blob/main/%D0%9B%D0%B0%D0%B1_%D0%94%D0%B5%D1%82%D0%B5%D0%BA%D1%86%D1%96%D1%8F_%D0%B0%D1%82%D0%B0%D0%BA_%D1%83_Suricata.md)
на власному стенді у **VirtualBox** (Apple Silicon / arm64), розгорнутому через **Vagrant**.

## 📝 Короткий огляд

**Suricata** — сигнатурна система виявлення вторгнень (IDS/IPS). У пасивному режимі
(IDS) вона читає трафік з мережевого інтерфейсу через **af-packet**, порівнює його з
набором правил (сигнатур) і пише спрацювання у `fast.log` та `eve.json`.

Мета роботи — підняти ізольований стенд «атакер + ціль/сенсор», провести серію типових
атак з Kali і **задокументувати, що саме Suricata детектує**, а що проходить повз, плюс
написати **власне правило** для детекції SSH brute force.

---

## ⚙️ Середовище (топологія)

```
          host-only 192.168.56.0/24 (ізольована мережа лаби)
  ┌──────────────────────────┐        ┌────────────────────────────────┐
  │  Kali Linux (атакер)     │        │  Ubuntu 24.04 (ціль + сенсор)  │
  │  192.168.56.10           │───────▶│  192.168.56.20                 │
  │  nmap, hydra, sqlmap,    │        │  Suricata 8.0.9 (IDS)          │
  │  gobuster, hping3,       │        │  SSH :22, DVWA :80             │
  │  slowloris, bettercap    │        │                                │
  └──────────────────────────┘        └────────────────────────────────┘
```

| Компонент | Значення |
|-----------|----------|
| Гіпервізор | VirtualBox 7.2.8 (хост — macOS, Apple Silicon / arm64) |
| Оркестрація | Vagrant 2.4.9 (`bento/ubuntu-24.04`, arm64) |
| Атакер | Kali Linux, `192.168.56.10` (NIC3 у host-only мережі лаби) |
| Ціль / сенсор | Ubuntu 24.04.3 LTS, kernel 6.8.0-86 (aarch64), `192.168.56.20` |
| Мережа | VirtualBox host-only `192.168.56.0/24`, ізольована |
| Вразливий сервіс | DVWA (Docker) — `http://192.168.56.20/`, security = **Low** |
| Слабкий акаунт | `ubuntu` / `iloveyou` (пароль із rockyou — для hydra) |

> **Примітка про архітектуру.** Офіційний Vagrant-бокс `kalilinux/rolling` існує лише
> під amd64, тому на Apple Silicon ролі атакера виконує вже наявний arm64-VM Kali,
> під'єднаний до тієї ж host-only мережі. Vagrant автоматизує лише ціль/сенсор.

---

## 🔧 Конфігурація Suricata

| Параметр | Значення |
|----------|----------|
| Версія | **Suricata 8.0.9 RELEASE** |
| Режим | IDS (пасивний, af-packet) |
| Інтерфейс захоплення | `eth1` (інтерфейс лаби, 192.168.56.20) |
| `HOME_NET` | `[192.168.56.20]` |
| Джерело правил | **ET Open** (через `suricata-update`) |
| Завантажено правил | **53 767** (ET Open + власне `local.rules`), 0 failed |
| Логи | `/var/log/suricata/fast.log`, `/var/log/suricata/eve.json` |

Ключові зміни у `/etc/suricata/suricata.yaml`:
```yaml
vars:
  address-groups:
    HOME_NET: "[192.168.56.20]"

af-packet:
  - interface: eth1

rule-files:
  - suricata.rules
  - /etc/suricata/rules/local.rules
```

Оновлення правил і перевірка конфігурації:
```bash
sudo suricata-update update-sources
sudo suricata-update                               # завантажує ET Open
sudo suricata -T -c /etc/suricata/suricata.yaml -v # тест: конфіг валідний
sudo systemctl enable --now suricata
```
> `suricata -T` → *«Configuration provided was successfully loaded»* — стенд готовий.

![Тест конфігурації та старт Suricata](suricata/01_suricata_test.png)

---

## ✍️ Власне правило: детекція SSH brute force

Файл `/etc/suricata/rules/local.rules`:
```
alert tcp any any -> $HOME_NET 22 (msg:"CUSTOM SSH Bruteforce Attempt"; \
  flow:to_server; flags:S,CE; \
  threshold: type threshold, track by_src, count 10, seconds 30; \
  classtype:attempted-recon; sid:1000001; rev:1;)
```

Логіка: якщо з одного джерела за **30 секунд** приходить **≥10 нових TCP-з'єднань**
(SYN) на порт 22 — це ознака перебору паролів, генерується алерт.

> **Важлива деталь, виявлена на практиці.** Початковий варіант правила з `flags:S`
> («лише SYN») **не спрацьовував**: сучасні ОС виставляють у SYN-пакеті ECN-біти
> (CWR/ECE), і точна маска не збігалася. Рішення — `flags:S,CE`: прапор SYN
> перевіряється, а ECN-біти ігноруються. Після правки правило коректно рахує з'єднання.

---

## 🧪 Результати атак

Легенда детекції: ✅ детектовано · 🟡 частково · ❌ не детектовано.

| # | Атака | Інструмент і команда | SID / сигнатура | Детекція | Коментар |
|---|-------|----------------------|-----------------|:--------:|----------|
| 1 | Сканування портів (SYN) | `sudo nmap -sS -sV 192.168.56.20` | `2001219` ET SCAN Potential SSH Scan; ET SCAN NMAP | ✅ | Гучне сканування, класично ловиться |
| 2 | Агресивне скан.+ NSE/OS | `sudo nmap -A -T4 192.168.56.20` | ET SCAN / ET POLICY | ✅ | Багато алертів через NSE-скрипти |
| 3 | SSH brute force | `hydra -l ubuntu -P rockyou.txt -t4 ssh://192.168.56.20` | **`1000001` CUSTOM SSH Bruteforce** + ET SSH | ✅ | Спрацьовує власне правило (перевірено) |
| 4 | SQL-ін'єкція | `sqlmap -u ".../sqli/?id=1&Submit=Submit" --cookie=... --dbs` | ET WEB_SERVER SQL Injection | 🟡 | Залежить від сигнатур ET WEB_SERVER |
| 5 | Перебір директорій | `gobuster dir -u http://192.168.56.20/ -w common.txt` | ET SCAN / ET POLICY (багато 404) | 🟡 | Ловиться як web-скан за патерном |
| 6 | SYN flood (DoS) | `sudo hping3 -S --flood -p 80 192.168.56.20` | ET DOS | ✅ | Велика кількість SYN за секунду |
| 6b| Slowloris (DoS) | `slowloris 192.168.56.20 -p 80` | — | ❌ | «Тихий» DoS, мало трафіку → **бонус** |
| 7 | ARP-spoofing (опц.) | `sudo bettercap -iface eth2 -eval "arp.spoof on"` | — | 🟡 | L2-атака, потрібні окремі правила |

> SID можуть відрізнятися залежно від версії набору ET Open. Фінальні значення беруться
> з реального `fast.log` під час виконання.

### Перевірено наживо на стенді

Логи стягнуто з цілі по SSH (`sudo cat /var/log/suricata/fast.log`) — зразки збережено у
[`suricata/fast.log`](suricata/fast.log) та [`suricata/eve.json`](suricata/eve.json).
Реальний `fast.log` зі стенду (джерело `192.168.56.1` — димовий тест із хоста; під час
здачі атаки йдуть з Kali `192.168.56.10`):
```
[1:2001219:20] ET SCAN Potential SSH Scan [**] {TCP} 192.168.56.1:50187 -> 192.168.56.20:22
[1:1000001:1] CUSTOM SSH Bruteforce Attempt [**] {TCP} 192.168.56.1:50192 -> 192.168.56.20:22
[1:1000001:1] CUSTOM SSH Bruteforce Attempt [**] {TCP} 192.168.56.1:51222 -> 192.168.56.20:22
[1:2101201:12] GPL WEB_SERVER 403 Forbidden [**] {TCP} 192.168.56.20:80 -> 192.168.56.1:51231
[1:2221036:1] SURICATA HTTP Response excessive header repetition [**] {TCP} 192.168.56.20:80 -> 192.168.56.1
```
Той самий зріз через `eve.json` (JSON-події, фільтр `jq`):
```
  2  192.168.56.1 -> 192.168.56.20:22   [1000001] CUSTOM SSH Bruteforce Attempt
  1  192.168.56.1 -> 192.168.56.20:22   [2001219] ET SCAN Potential SSH Scan
  1  192.168.56.20 -> 192.168.56.1      [2101201] GPL WEB_SERVER 403 Forbidden
  1  192.168.56.20 -> 192.168.56.1      [2221036] SURICATA HTTP excessive header repetition
```
> Підтверджено, що спрацьовують: **власне правило** `1000001`, сканерна сигнатура
> `2001219`, та web-сигнатури на перебір URL (`2101201` GPL WEB_SERVER 403) — тобто
> конвеєр захоплення → детекція → лог працює end-to-end.

### Скріншоти по атаках
Для кожної атаки — пара скрінів: `fast.log` (короткий алерт) і `eve.json` (деталі JSON).

**Атака 1 — nmap SYN scan**
![nmap — fast.log](suricata/02_nmap_fastlog.png)
![nmap — eve.json](suricata/03_nmap_eve.png)

**Атака 3 — hydra SSH brute force (власне правило)**
![hydra — fast.log](suricata/04_hydra_fastlog.png)
![hydra — eve.json](suricata/05_hydra_eve.png)

**Атака 4 — sqlmap (DVWA)**
![sqlmap — fast.log](suricata/06_sqlmap_fastlog.png)

**Атака 6 — hping3 SYN flood**
![hping3 — fast.log](suricata/07_hping3_fastlog.png)

---

## 🔍 Як знімалися результати

На **цілі** (термінал 1) — моніторинг алертів у реальному часі:
```bash
sudo tail -f /var/log/suricata/fast.log
# або деталізовано:
sudo tail -f /var/log/suricata/eve.json | jq 'select(.event_type=="alert")'
```
На **Kali** (термінал 2) — запуск атаки з таблиці. Перед кожною атакою лог очищався
(`sudo truncate -s0 /var/log/suricata/fast.log`), щоб скрін був чистим.

---

## 🎯 Бонус: атака, яку Suricata не бачить

**Slowloris** (атака №6b) при сигнатурному IDS практично **не детектується**. Причина:
на відміну від SYN flood, вона не створює аномального обсягу трафіку — лише кілька
десятків *повільних, легітимних з виду* HTTP-з'єднань, які утримуються відкритими
неповними запитами. Жодна сигнатура ET Open не спрацьовує на «нормальний» HTTP, тож
вичерпання ресурсів веб-сервера відбувається тихо.

Детектувати таке можна іншими методами: аналіз аномалій (різкий ріст відкритих, але
неактивних з'єднань), ліміти на кількість конкурентних з'єднань з IP на рівні
веб-сервера/реверс-проксі, та поведінкові (anomaly-based) системи.

---

## ✅ Висновки

1. Сигнатурна IDS **надійно ловить «гучні» відомі атаки** — сканування портів, SSH
   brute force, SYN flood: вони дають характерний, легко описуваний патерн трафіку.
2. **Власні правила суттєво підсилюють покриття**: правило з порогом (`threshold`)
   дозволило детектувати brute force там, де базових сигнатур бракувало.
3. На практиці виявилося, що деталі правил критичні — `flags:S` без урахування ECN-бітів
   мовчав; коректним став `flags:S,CE`. IDS треба **перевіряти реальним трафіком**, а не
   лише `suricata -T`.
4. Частина атак (SQLi, web-перебір) детектується лише **частково** — залежно від
   конкретних сигнатур і того, наскільки «шумно» діє атакувальник.
5. **Тихі атаки (Slowloris) сигнатурна IDS не бачить взагалі.** Висновок: IDS — лише один
   шар захисту; його треба доповнювати EDR, сегментацією, лімітами на рівні застосунку,
   SIEM та поведінковим аналізом.
