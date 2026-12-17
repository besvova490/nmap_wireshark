#!/usr/bin/env bash
#
# Встановлення інструментів атакера у Kali.
# Запускати В KALI:  sudo bash kali-setup.sh
#
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "[*] apt update ..."
apt-get update -y

echo "[*] Встановлення інструментів лаби ..."
apt-get install -y \
  nmap hydra metasploit-framework sqlmap gobuster \
  hping3 bettercap slowloris wordlists netcat-openbsd curl

echo "[*] Розпакування rockyou.txt ..."
if [ -f /usr/share/wordlists/rockyou.txt.gz ] && [ ! -f /usr/share/wordlists/rockyou.txt ]; then
  gunzip -k /usr/share/wordlists/rockyou.txt.gz
fi

echo "[*] SSH-сервер ..."
systemctl enable --now ssh

cat <<'EOF'

[OK] Kali готова.
  rockyou:   /usr/share/wordlists/rockyou.txt
  dirb/common.txt: /usr/share/wordlists/dirb/common.txt
  Ціль:      192.168.56.20

Перевірка: ping -c3 192.168.56.20
EOF
