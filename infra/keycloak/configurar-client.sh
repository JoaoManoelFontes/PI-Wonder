#!/bin/bash
set -eu
umask 077
export HOME=/tmp
cliente_cli=/opt/keycloak/bin/kcadm.sh
configuracao=/tmp/kcadm.config
trap 'rm -f "$configuracao"' EXIT

if [[ ! "$APP_DOMAIN" =~ ^([a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ ]]; then
  echo 'APP_DOMAIN deve conter apenas um hostname DNS.' >&2
  exit 1
fi

# O CLI da mesma imagem do servidor espera importacao/readiness, com limite.
autenticado=false
for tentativa in {1..30}; do
  if "$cliente_cli" config credentials --config "$configuracao" --server http://keycloak:8080 \
      --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null 2>&1; then
    autenticado=true
    break
  fi
  sleep 5
done
if [ "$autenticado" != true ]; then
  echo 'Bootstrap Keycloak falhou: readiness ou autenticacao administrativa.' >&2
  exit 1
fi

# Sem -f/-n, update consulta a representacao atual antes de aplicar os campos.
# Preserva PKCE, usuarios, papeis e demais atributos.
identificador=$("$cliente_cli" get clients --config "$configuracao" -r wonder -q clientId=wonder-web --fields id --format csv --noquotes 2>/dev/null)
if [[ ! "$identificador" =~ ^[a-zA-Z0-9-]+$ ]]; then
  echo 'Bootstrap Keycloak falhou: client wonder-web ausente ou ambiguo.' >&2
  exit 1
fi
if ! "$cliente_cli" update "clients/$identificador" --config "$configuracao" -r wonder \
    -s "redirectUris=[\"http://localhost:8082/*\",\"wonder://auth\",\"https://${APP_DOMAIN}/*\"]" \
    -s "webOrigins=[\"http://localhost:8080\",\"http://localhost:8082\",\"https://${APP_DOMAIN}\"]" \
    -s 'attributes."post.logout.redirect.uris"="+"' >/dev/null 2>&1; then
  echo 'Bootstrap Keycloak falhou ao atualizar o client.' >&2
  exit 1
fi
# Logout aceita os redirects registrados, inclusive em realms persistentes.
echo 'Client wonder-web configurado.'
