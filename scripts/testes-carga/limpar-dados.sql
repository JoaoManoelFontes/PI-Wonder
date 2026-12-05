\set ON_ERROR_STOP on

BEGIN;

SELECT pg_advisory_xact_lock(20261203);

DELETE FROM avaliacoes
WHERE agendamento_id IN (
    SELECT id
    FROM agendamentos
    WHERE cliente_id = '90000000-0000-0000-0000-000000000001'
);

DELETE FROM historico_agendamentos
WHERE agendamento_id IN (
    SELECT id
    FROM agendamentos
    WHERE cliente_id = '90000000-0000-0000-0000-000000000001'
);

DELETE FROM agendamentos
WHERE cliente_id = '90000000-0000-0000-0000-000000000001';

DELETE FROM servicos
WHERE prestador_id IN (
    SELECT id
    FROM prestadores
    WHERE perfil_usuario_id = '90000000-0000-0000-0000-000000000002'
)
AND nome = 'Carga - Serviço de exportação';

DELETE FROM prestadores
WHERE perfil_usuario_id = '90000000-0000-0000-0000-000000000002';

DELETE FROM perfis_usuarios
WHERE id IN (
    '90000000-0000-0000-0000-000000000001',
    '90000000-0000-0000-0000-000000000002'
);

COMMIT;
