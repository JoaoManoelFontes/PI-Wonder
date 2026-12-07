#!/bin/sh
set -eu

case "$EXPO_WEB_DIST_PATH" in
  /*) ;;
  *) echo 'EXPO_WEB_DIST_PATH deve ser absoluto.' >&2; exit 1 ;;
esac
if [ ! -d /srv/expo-web ] || [ ! -r /srv/expo-web/index.html ] || [ ! -f /srv/expo-web/index.html ]; then
  echo 'Build Expo ausente ou index.html ilegivel.' >&2
  exit 1
fi

# Restringir interpolacoes a hostnames DNS, sem esquema, porta ou path.
for dominio in "$APP_DOMAIN" "$API_DOMAIN" "$AUTH_DOMAIN" "$GRAFANA_DOMAIN" "$MAILHOG_DOMAIN" "$MINIO_API_DOMAIN" "$MINIO_CONSOLE_DOMAIN"; do
  if ! printf '%s\n' "$dominio" | grep -Eq '^([a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$'; then
    echo 'Hostname publico invalido.' >&2
    exit 1
  fi
done
if ! printf '%s\n' "$CADDY_BASIC_AUTH_USER" | grep -Eq '^[a-zA-Z0-9_.-]+$'; then
  echo 'Usuario Basic Auth invalido.' >&2
  exit 1
fi
if ! printf '%s\n' "$CADDY_BASIC_AUTH_HASH" | grep -Eq '^\$2[aby]\$(0[4-9]|[12][0-9]|3[01])\$[./A-Za-z0-9]{53}$'; then
  echo 'CADDY_BASIC_AUTH_HASH deve conter um hash bcrypt valido; use aspas simples no .env.' >&2
  exit 1
fi
# Nao imprimir a configuracao adaptada, pois contem o hash.
caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
