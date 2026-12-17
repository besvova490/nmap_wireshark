#!/usr/bin/env bash
#
# Під'єднати існуючий VirtualBox VM "kali_linux" до host-only мережі лаби
# (тієї, яку створив `vagrant up` з діапазоном 192.168.56.0/24).
# Запускати на МАКУ, після `vagrant up`.
#
set -euo pipefail

KALI_VM="${KALI_VM:-kali_linux}"
LAB_SUBNET_PREFIX="192.168.56"

echo "[*] Пошук host-only мережі лаби (${LAB_SUBNET_PREFIX}.x) ..."
# Серед hostonlynets знайти ту, де LowerIP починається з 192.168.56.
NET_NAME="$(VBoxManage list hostonlynets | awk -v p="${LAB_SUBNET_PREFIX}." '
  /^Name:/        {name=$2}
  /^LowerIP:/     {if ($2 ~ "^"p) {print name; exit}}
')"

if [ -z "${NET_NAME}" ]; then
  echo "!! Host-only мережу ${LAB_SUBNET_PREFIX}.x не знайдено."
  echo "   Спочатку виконайте: vagrant up"
  exit 1
fi
echo "[*] Мережа: ${NET_NAME}"

# Якщо Kali запущена — коректно вимкнути.
STATE="$(VBoxManage showvminfo "${KALI_VM}" --machinereadable | sed -n 's/^VMState="\(.*\)"/\1/p')"
if [ "${STATE}" = "running" ]; then
  echo "[!] ${KALI_VM} зараз запущена. Надсилаю ACPI shutdown ..."
  read -r -p "    Вимкнути ${KALI_VM} зараз? [y/N] " ans
  [ "${ans}" = "y" ] || { echo "Скасовано."; exit 1; }
  VBoxManage controlvm "${KALI_VM}" acpipowerbutton
  for _ in $(seq 1 30); do
    sleep 2
    STATE="$(VBoxManage showvminfo "${KALI_VM}" --machinereadable | sed -n 's/^VMState="\(.*\)"/\1/p')"
    [ "${STATE}" = "poweroff" ] && break
  done
  [ "${STATE}" = "poweroff" ] || { echo "!! Не вдалось вимкнути. Вимкніть вручну."; exit 1; }
fi

echo "[*] Під'єднання NIC3 ${KALI_VM} до ${NET_NAME} ..."
VBoxManage modifyvm "${KALI_VM}" \
  --nic3 hostonlynet \
  --host-only-net3 "${NET_NAME}" \
  --nicpromisc3 allow-all

echo "[*] Запуск ${KALI_VM} ..."
VBoxManage startvm "${KALI_VM}" --type gui

cat <<EOF

[OK] ${KALI_VM} під'єднано до мережі лаби (NIC3).
     NIC1 (NAT, інтернет) і NIC2 не змінювались.

Далі В САМІЙ KALI (термінал):
  # знайти новий інтерфейс (той, що без IP), напр. eth2:
  ip -br a
  # задати статичний IP лаби:
  sudo nmcli con add type ethernet ifname eth2 con-name lab \\
       ip4 192.168.56.10/24 && sudo nmcli con up lab
  # увімкнути SSH:
  sudo systemctl enable --now ssh

Перевірка з Kali:   ping -c3 192.168.56.20
EOF
