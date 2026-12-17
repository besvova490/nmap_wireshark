# Suricata lab — середовище для «Детекція атак у Suricata»

Автоматичний стенд для лаби: **ціль + сенсор Suricata** піднімається через
Vagrant, **атакер — існуючий VirtualBox VM `kali_linux`**.

```
        host-only 192.168.56.0/24 (ізольована)
  ┌──────────────────────┐        ┌──────────────────────────────┐
  │  Kali (kali_linux)   │        │  Ubuntu 24.04  (Vagrant)     │
  │  192.168.56.10       │───────▶│  192.168.56.20               │
  │  атакер              │        │  Suricata (IDS) + ціль       │
  │  nmap/hydra/sqlmap/..│        │  SSH :22, DVWA :80           │
  └──────────────────────┘        └──────────────────────────────┘
```

> Хост — Apple Silicon (arm64). Офіційний box `kalilinux/rolling` існує лише
> під amd64, тому як атакер використовується вже наявний arm64-VM `kali_linux`.
> Усі сервіси слухають **тільки** на host-only IP — назовні нічого не світиться.

## Що вже налаштовано автоматично (на цілі)
- Suricata зі stable-PPA, `HOME_NET = [192.168.56.20]`, af-packet на інтерфейсі лаби.
- Правила **ET Open** (`suricata-update`) + кастомне `rules/local.rules` (SSH brute force, `sid:1000001`).
- Слабкий SSH-користувач `ubuntu:iloveyou` (пароль із rockyou — для hydra).
- **DVWA** на `http://192.168.56.20/` (admin/password, security=low).

---

## Запуск

### 1. Підняти ціль/сенсор
```bash
cd suricata-lab
vagrant up            # ~10–15 хв: качає box, ставить Suricata, збирає Docker
```

### 2. Під'єднати Kali до мережі лаби (на Маку)
```bash
./scripts/attach-kali.sh
```
Скрипт знайде host-only мережу лаби, коректно вимкне `kali_linux` (запитає
підтвердження), додасть їй NIC3 у цю мережу і знову запустить. NIC1 (NAT,
інтернет) не чіпається.

### 3. Налаштувати Kali (у вікні Kali)
```bash
ip -br a                                   # знайти новий інтерфейс без IP (напр. eth2)
sudo nmcli con add type ethernet ifname eth2 con-name lab \
     ip4 192.168.56.10/24
sudo nmcli con up lab
sudo systemctl enable --now ssh
```

### 4. Поставити інструменти в Kali
З Маку:
```bash
scp suricata-lab/scripts/kali-setup.sh kali@192.168.56.10:/tmp/
ssh kali@192.168.56.10 'sudo bash /tmp/kali-setup.sh'
```

### 5. Перевірка зв'язності
```bash
# з Kali
ping -c3 192.168.56.20
# з Маку
ssh ubuntu@192.168.56.20      # пароль: iloveyou  (або: vagrant ssh)
curl -s http://192.168.56.20/ | head
```

### 6. Ініціалізувати DVWA
Браузер → `http://192.168.56.20/` → логін `admin` / `password` →
**Create / Reset Database** → у *DVWA Security* виставити **Low**.

---

## Моніторинг алертів (на цілі)
Окремий термінал (`vagrant ssh` або `ssh ubuntu@192.168.56.20`):
```bash
sudo watch-alerts                 # красиві алерти з eve.json
sudo watch-alerts raw             # сирий fast.log
# або вручну:
sudo tail -f /var/log/suricata/fast.log
sudo tail -f /var/log/suricata/eve.json | jq 'select(.event_type=="alert")'
```

---

## Атаки (виконувати з Kali, `192.168.56.10`)

| # | Атака | Команда |
|---|-------|---------|
| 1 | Nmap SYN + версії/ОС | `sudo nmap -sS -sV -O 192.168.56.20` |
| 1b| Nmap агресивний + NSE | `sudo nmap -A -T4 192.168.56.20` |
| 2 | Hydra SSH brute force | `hydra -l ubuntu -P /usr/share/wordlists/rockyou.txt -t 4 ssh://192.168.56.20` |
| 3 | sqlmap (DVWA SQLi) | див. нижче |
| 4 | gobuster (dir brute) | `gobuster dir -u http://192.168.56.20/ -w /usr/share/wordlists/dirb/common.txt` |
| 5 | hping3 SYN flood | `sudo hping3 -S --flood -p 80 192.168.56.20` |
| 5b| slowloris | `slowloris 192.168.56.20 -p 80` |
| 6 | bettercap ARP spoof (опц.) | див. нижче |

**#3 — sqlmap проти DVWA.** Скопіюй `PHPSESSID` і `security=low` cookie з браузера:
```bash
sqlmap -u "http://192.168.56.20/vulnerabilities/sqli/?id=1&Submit=Submit" \
  --cookie="PHPSESSID=<твій>; security=low" --batch --dbs
# далі: --dump -D dvwa -T users
```

**#6 — bettercap ARP spoof (опційно):**
```bash
sudo bettercap -iface eth2 -eval \
  "set arp.spoof.targets 192.168.56.20; arp.spoof on; net.sniff on"
```

Кастомне правило SSH brute force (`sid:1000001`) спрацьовує після ~10 з'єднань
за 30 с — його видно поряд з ET-алертами hydra.

---

## Troubleshooting
- **Немає алертів від nmap.** Перевір, що Suricata слухає правильний інтерфейс:
  `sudo suricata --dump-config | grep af-packet -A3`; що NIC2 у promisc
  (`VBoxManage showvminfo suricata-target --machinereadable | grep nicpromisc`).
- **`suricata -T` падає.** `sudo suricata -T -c /etc/suricata/suricata.yaml -v`
  покаже рядок помилки. Правила: `sudo suricata-update && sudo systemctl restart suricata`.
- **Порожній `/var/lib/suricata/rules/suricata.rules`.** `sudo suricata-update update-sources && sudo suricata-update`.
- **DVWA не піднімається.** `cd /opt/lab && sudo docker compose logs dvwa`;
  перезапуск: `sudo docker compose up -d`.
- **Kali не бачить ціль.** Переконайся, що NIC3 Kali і NIC2 цілі в ОДНІЙ
  host-only мережі (`VBoxManage list hostonlynets`), і IP у Kali — `192.168.56.10/24`.
- **Повторний провіжн:** `vagrant provision` (скрипт ідемпотентний).

## Прибирання
```bash
vagrant destroy -f                    # знести ціль
# Kali лишається; за бажання прибрати NIC3:
VBoxManage modifyvm kali_linux --nic3 none
```
