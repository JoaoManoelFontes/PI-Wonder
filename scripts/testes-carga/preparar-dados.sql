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

INSERT INTO perfis_usuarios (id, keycloak_id, numero_telefone)
VALUES
    (
        '90000000-0000-0000-0000-000000000001',
        '91000000-0000-0000-0000-000000000001',
        '84900000001'
    ),
    (
        '90000000-0000-0000-0000-000000000002',
        '91000000-0000-0000-0000-000000000002',
        '84900000002'
    )
ON CONFLICT (id) DO UPDATE
SET keycloak_id = EXCLUDED.keycloak_id,
    numero_telefone = EXCLUDED.numero_telefone,
    atualizado_em = CURRENT_TIMESTAMP;

INSERT INTO prestadores (
    perfil_usuario_id,
    nome_estab,
    documento,
    endereco,
    numero,
    bairro,
    cidade,
    estado,
    complemento,
    status,
    enviado_em,
    aprovado_em,
    aprovado_por,
    ativo
)
VALUES (
    '90000000-0000-0000-0000-000000000002',
    'Carga - Exportações',
    '90000000000190',
    'Rua dos Testes',
    '100',
    'Centro',
    'Natal',
    'RN',
    'Massa controlada',
    'ATIVO',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP,
    'testes-carga',
    TRUE
)
ON CONFLICT (perfil_usuario_id) DO UPDATE
SET nome_estab = EXCLUDED.nome_estab,
    documento = EXCLUDED.documento,
    endereco = EXCLUDED.endereco,
    numero = EXCLUDED.numero,
    bairro = EXCLUDED.bairro,
    cidade = EXCLUDED.cidade,
    estado = EXCLUDED.estado,
    complemento = EXCLUDED.complemento,
    status = EXCLUDED.status,
    ativo = EXCLUDED.ativo,
    atualizado_em = CURRENT_TIMESTAMP;

INSERT INTO servicos (prestador_id, categoria_id, nome, preco, duracao_min, status)
SELECT
    prestador.id,
    categoria.id,
    'Carga - Serviço de exportação',
    50.00,
    30,
    'ATIVO'
FROM prestadores prestador
JOIN categorias categoria ON categoria.nome = 'Cabelo'
WHERE prestador.perfil_usuario_id = '90000000-0000-0000-0000-000000000002'
  AND NOT EXISTS (
      SELECT 1
      FROM servicos servico
      WHERE servico.prestador_id = prestador.id
        AND servico.nome = 'Carga - Serviço de exportação'
  );

INSERT INTO agendamentos (cliente_id, prestador_id, servico_id, inicio, fim, status)
SELECT
    '90000000-0000-0000-0000-000000000001',
    prestador.id,
    servico.id,
    dia::date + TIME '08:00' + indice_horario * INTERVAL '30 minutes',
    dia::date + TIME '08:30' + indice_horario * INTERVAL '30 minutes',
    CASE indice_horario % 4
        WHEN 0 THEN 'PENDENTE'
        WHEN 1 THEN 'CONFIRMADO'
        WHEN 2 THEN 'CANCELADO'
        ELSE 'CONCLUIDO'
    END
FROM generate_series(DATE '2026-01-01', DATE '2026-12-31', INTERVAL '1 day') AS datas(dia)
CROSS JOIN generate_series(0, 19) AS horarios(indice_horario)
JOIN prestadores prestador
    ON prestador.perfil_usuario_id = '90000000-0000-0000-0000-000000000002'
JOIN servicos servico
    ON servico.prestador_id = prestador.id
   AND servico.nome = 'Carga - Serviço de exportação';

COMMIT;

SELECT
    COUNT(*) AS total,
    COUNT(*) FILTER (WHERE status = 'PENDENTE') AS pendentes,
    COUNT(*) FILTER (WHERE status = 'CONFIRMADO') AS confirmados,
    COUNT(*) FILTER (WHERE status = 'CANCELADO') AS cancelados,
    COUNT(*) FILTER (WHERE status = 'CONCLUIDO') AS concluidos,
    MIN(inicio)::date AS data_inicial,
    MAX(inicio)::date AS data_final
FROM agendamentos
WHERE cliente_id = '90000000-0000-0000-0000-000000000001';
