\set ON_ERROR_STOP on
\set usuario_metrics ''
\set senha_metrics ''
\set usuario_administrador ''
\getenv usuario_metrics POSTGRES_METRICS_USER
\getenv senha_metrics POSTGRES_METRICS_PASSWORD
\getenv usuario_administrador POSTGRES_USER

-- Validar antes de modificar roles, inclusive na execução manual em banco antigo.
SELECT btrim(:'usuario_metrics') <> ''
       AND :'senha_metrics' <> ''
       AND :'usuario_metrics' <> :'usuario_administrador'
       AND :'usuario_metrics' <> current_user
       AND :'usuario_metrics' <> 'postgres' AS configuracao_valida
\gset
\if :configuracao_valida
\else
DO $$ BEGIN
    RAISE EXCEPTION 'Defina usuário e senha de métricas; o usuário deve ser diferente do administrador e de postgres.';
END $$;
\endif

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
