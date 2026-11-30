\set ON_ERROR_STOP on
\getenv usuario_metrics POSTGRES_METRICS_USER
\getenv senha_metrics POSTGRES_METRICS_PASSWORD

-- Não use o usuário da aplicação: somente monitoramento e conexão ao banco atual.
SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION', :'usuario_metrics')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'usuario_metrics')
\gexec
SELECT format('ALTER ROLE %I WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD %L',
              :'usuario_metrics', :'senha_metrics')
\gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO %I', current_database(), :'usuario_metrics')
\gexec
SELECT format('GRANT pg_monitor TO %I', :'usuario_metrics')
\gexec
