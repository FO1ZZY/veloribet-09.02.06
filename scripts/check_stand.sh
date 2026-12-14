#!/usr/bin/env bash
# ==============================================================================
# Велорибет (https://veloribet.online) — Скрипт быстрой самопроверки стенда
# Демонстрационный экзамен 09.02.06 (Модуль 1) · Запуск с HQ-CLI
# ==============================================================================
set -u

DOMAIN="au-team.irpo"
HQ_GW="192.168.100.65"
HQ_SRV="192.168.100.2"
BR_SRV="192.168.200.2"
SSH_PORT="2024"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain)   DOMAIN="$2"; shift 2 ;;
    --hq-gw)    HQ_GW="$2"; shift 2 ;;
    --hq-srv)   HQ_SRV="$2"; shift 2 ;;
    --br-srv)   BR_SRV="$2"; shift 2 ;;
    --ssh-port) SSH_PORT="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [--domain au-team.irpo] [--hq-gw IP] [--hq-srv IP] [--br-srv IP] [--ssh-port PORT]"
      exit 0
      ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

PASS=0
FAIL=0
ok()   { echo -e "\033[32m[ OK ]\033[0m $1"; PASS=$((PASS + 1)); }
fail() { echo -e "\033[31m[FAIL]\033[0m $1"; FAIL=$((FAIL + 1)); }

echo "============================================================"
echo "  Велорибет · Самопроверка стенда 09.02.06 (Модуль 1)"
echo "  Домен: $DOMAIN | HQ-SRV: $HQ_SRV | BR-SRV: $BR_SRV"
echo "============================================================"

# 1. Hostname
HN=$(hostname -f 2>/dev/null || hostname)
[[ "$HN" == *"$DOMAIN"* ]] && ok "Hostname: $HN" || fail "Hostname не содержит домен $DOMAIN ($HN)"

# 2. Default route & IP
DEF_GW=$(ip route show default | awk '{print $3; exit}')
[[ -n "$DEF_GW" ]] && ok "Шлюз по умолчанию получен: $DEF_GW" || fail "Отсутствует маршрут по умолчанию (проверь DHCP)"

# 3. Connectivity checks
ping -c 1 -W 2 "$HQ_GW"  >/dev/null 2>&1 && ok "Ping шлюза HQ ($HQ_GW)"        || fail "Нет пинга до шлюза HQ ($HQ_GW)"
ping -c 1 -W 2 "$HQ_SRV" >/dev/null 2>&1 && ok "Ping HQ-SRV ($HQ_SRV)"         || fail "Нет пинга до HQ-SRV ($HQ_SRV)"
ping -c 1 -W 2 "$BR_SRV" >/dev/null 2>&1 && ok "Ping BR-SRV ($BR_SRV, OSPF)"   || fail "Нет пинга до BR-SRV ($BR_SRV — проверь GRE/OSPF)"
ping -c 1 -W 2 8.8.8.8   >/dev/null 2>&1 && ok "Ping 8.8.8.8 (NAT / Интернет)" || fail "Нет выхода в Интернет (проверь NAT на HQ-RTR/ISP)"

# 4. DNS checks
if command -v host >/dev/null 2>&1; then
  host "hq-srv.$DOMAIN" >/dev/null 2>&1 && ok "DNS A: hq-srv.$DOMAIN"   || fail "DNS не резолвит hq-srv.$DOMAIN"
  host "br-srv.$DOMAIN" >/dev/null 2>&1 && ok "DNS A: br-srv.$DOMAIN"   || fail "DNS не резолвит br-srv.$DOMAIN"
  host "moodle.$DOMAIN" >/dev/null 2>&1 && ok "DNS CNAME: moodle.$DOMAIN" || fail "DNS не резолвит moodle.$DOMAIN"
  host "$HQ_SRV"        >/dev/null 2>&1 && ok "DNS PTR: $HQ_SRV"        || fail "DNS не резолвит обратную запись $HQ_SRV"
  host ya.ru            >/dev/null 2>&1 && ok "DNS внешний: ya.ru"      || fail "DNS не резолвит внешние домены (forwarders/dnssec)"
else
  fail "Утилита host не найдена (установи bind-utils)"
fi

# 5. SSH port checks
if command -v nc >/dev/null 2>&1; then
  nc -zw2 "$HQ_SRV" "$SSH_PORT" >/dev/null 2>&1 && ok "SSH порт $SSH_PORT открыт на HQ-SRV" || fail "SSH порт $SSH_PORT недоступен на HQ-SRV"
  nc -zw2 "$BR_SRV" "$SSH_PORT" >/dev/null 2>&1 && ok "SSH порт $SSH_PORT открыт на BR-SRV" || fail "SSH порт $SSH_PORT недоступен на BR-SRV"
else
  timeout 2 bash -c "</dev/tcp/$HQ_SRV/$SSH_PORT" 2>/dev/null && ok "SSH порт $SSH_PORT открыт на HQ-SRV" || fail "SSH порт $SSH_PORT недоступен на HQ-SRV"
  timeout 2 bash -c "</dev/tcp/$BR_SRV/$SSH_PORT" 2>/dev/null && ok "SSH порт $SSH_PORT открыт на BR-SRV" || fail "SSH порт $SSH_PORT недоступен на BR-SRV"
fi

echo "------------------------------------------------------------"
echo "  Итого: PASS=$PASS | FAIL=$FAIL"
echo "  Подробная методичка и разбор ошибок: https://veloribet.online"
echo "============================================================"
[[ "$FAIL" -eq 0 ]]
