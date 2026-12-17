#!/usr/bin/env bash
#
# Provision цілі + сенсора Suricata (Ubuntu 24.04).
# Ідемпотентний: можна виконувати повторно (vagrant provision).
#
set -euo pipefail

LAB_IP="192.168.56.20"
WEAK_USER="ubuntu"
WEAK_PASS="iloveyou"     # є на початку rockyou.txt -> hydra знайде швидко
LAB_DIR="/tmp/lab"

log() { echo -e "\n\033[1;36m[+] $*\033[0m"; }

export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# 1. Пакети
# ---------------------------------------------------------------------------
log "Встановлення пакетів (Suricata, Docker, jq, ethtool)"
apt-get update -y
apt-get install -y software-properties-common curl ca-certificates jq ethtool

if [ ! -f /etc/apt/sources.list.d/oisf-ubuntu-suricata-stable-*.list ] \
   && ! ls /etc/apt/sources.list.d/ | grep -qi suricata; then
  add-apt-repository -y ppa:oisf/suricata-stable
  apt-get update -y
fi

apt-get install -y suricata
# Docker (docker.io + плагін compose v2).
apt-get install -y docker.io docker-compose-v2 || apt-get install -y docker.io docker-compose
systemctl enable --now docker

# ---------------------------------------------------------------------------
# 2. Визначення інтерфейсу лаби (той, де висить 192.168.56.20)
# ---------------------------------------------------------------------------
LAB_IFACE="$(ip -o -4 addr show | awk -v ip="$LAB_IP" '$4 ~ ip"/" {print $2; exit}')"
if [ -z "${LAB_IFACE}" ]; then
  # fallback: другий інтерфейс (NIC2 host-only)
  LAB_IFACE="$(ip -o link show | awk -F': ' '$2 !~ /lo/ {print $2}' | sed -n 2p)"
fi
log "Інтерфейс лаби: ${LAB_IFACE}"

# Вимкнути offload (інакше Suricata бачить "гігантські" пакети) — через systemd.
cat >/etc/systemd/system/suricata-nic-tune.service <<EOF
[Unit]
Description=Disable NIC offload for Suricata capture
Before=suricata.service
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/sbin/ethtool -K ${LAB_IFACE} gro off lro off gso off tso off
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now suricata-nic-tune.service || true

# ---------------------------------------------------------------------------
# 3. Конфіг Suricata
# ---------------------------------------------------------------------------
log "Налаштування /etc/suricata/suricata.yaml"
YAML=/etc/suricata/suricata.yaml
[ -f "${YAML}.lab.bak" ] || cp "${YAML}" "${YAML}.lab.bak"

# HOME_NET -> лише ціль.
sed -i -E "s#^(\s*HOME_NET:).*#\1 \"[${LAB_IP}]\"#" "${YAML}"

# af-packet: перший interface -> наш.
# Міняємо лише найперший рядок "- interface:" у блоці af-packet.
sed -i -E "0,/^(\s*)- interface:.*/s//\1- interface: ${LAB_IFACE}/" "${YAML}"

# Переконатися, що local.rules підключений у rule-files.
install -d -m755 /etc/suricata/rules
install -m644 "${LAB_DIR}/rules/local.rules" /etc/suricata/rules/local.rules
if ! grep -qE "^\s*-\s*/etc/suricata/rules/local.rules" "${YAML}"; then
  # Додати під "rule-files:".
  sed -i -E "/^rule-files:/a\\  - /etc/suricata/rules/local.rules" "${YAML}"
fi

# IFACE для systemd-сервісу suricata.
if grep -q '^IFACE=' /etc/default/suricata 2>/dev/null; then
  sed -i -E "s#^IFACE=.*#IFACE=${LAB_IFACE}#" /etc/default/suricata
elif [ -f /etc/default/suricata ]; then
  echo "IFACE=${LAB_IFACE}" >>/etc/default/suricata
fi

# ---------------------------------------------------------------------------
# 4. Правила ET Open + тест + старт
# ---------------------------------------------------------------------------
log "Оновлення правил (ET Open) через suricata-update"
suricata-update update-sources || true
suricata-update --no-test || suricata-update || true

log "Перевірка конфігурації: suricata -T"
suricata -T -c "${YAML}" -v

systemctl enable suricata
systemctl restart suricata

# ---------------------------------------------------------------------------
# 5. Слабкий SSH-доступ (для hydra)
# ---------------------------------------------------------------------------
log "Створення слабкого SSH-користувача '${WEAK_USER}'"
if ! id "${WEAK_USER}" >/dev/null 2>&1; then
  useradd -m -s /bin/bash "${WEAK_USER}"
fi
echo "${WEAK_USER}:${WEAK_PASS}" | chpasswd

cat >/etc/ssh/sshd_config.d/99-lab.conf <<'EOF'
PasswordAuthentication yes
PermitRootLogin no
EOF
systemctl restart ssh

# ---------------------------------------------------------------------------
# 6. Вразливі сервіси: DVWA (:80) + vsftpd 2.3.4 (:21, backdoor :6200)
# ---------------------------------------------------------------------------
log "Підняття вразливого веб-сервісу у Docker (DVWA)"
install -d -m755 /opt/lab
cp "${LAB_DIR}/provision/docker-compose.yml" /opt/lab/docker-compose.yml
# підставити IP у bind-адресу DVWA
sed -i "s#__LAB_IP__#${LAB_IP}#g" /opt/lab/docker-compose.yml

cd /opt/lab
docker compose up -d --build

# ---------------------------------------------------------------------------
# 7. Підсумок
# ---------------------------------------------------------------------------
cp "${LAB_DIR}/watch-alerts.sh" /usr/local/bin/watch-alerts
chmod +x /usr/local/bin/watch-alerts

cat <<EOF

============================================================
  ЦІЛЬ / СЕНСОР ГОТОВА
============================================================
  IP лаби        : ${LAB_IP}   (інтерфейс ${LAB_IFACE})
  Suricata       : $(systemctl is-active suricata)
  Сервіси        : SSH :22 (${WEAK_USER}/${WEAK_PASS}),
                   DVWA http://${LAB_IP}/  (admin/password, security=low)
  Логи Suricata  : /var/log/suricata/fast.log
                   /var/log/suricata/eve.json
  Перегляд алертів: sudo watch-alerts
============================================================
EOF
