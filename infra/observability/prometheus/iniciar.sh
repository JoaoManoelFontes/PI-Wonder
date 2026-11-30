#!/bin/sh
set -eu

: "${MINIO_METRICS_TOKEN:?Defina MINIO_METRICS_TOKEN no ambiente ou execute observability.ps1 -Acao GerarToken}"
case "$MINIO_METRICS_TOKEN" in
  *[!A-Za-z0-9_.-]*) echo 'MINIO_METRICS_TOKEN deve conter um JWT valido.' >&2; exit 1 ;;
esac

# Prometheus não expande variáveis de ambiente em authorization.credentials.
# O arquivo renderizado existe somente dentro do contêiner, com leitura restrita.
umask 077
sed "s/__MINIO_METRICS_TOKEN__/$MINIO_METRICS_TOKEN/g" /etc/prometheus/prometheus.yml > /tmp/prometheus.yml
exec /bin/prometheus --config.file=/tmp/prometheus.yml "$@"
