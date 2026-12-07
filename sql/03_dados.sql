-- =====================================================================
-- 03_dados.sql  |  DML: dados iniciais de teste
-- Executar DEPOIS do 02_regras.sql, uma única vez, em banco recém-criado
-- (os ids dependem da ordem de inserção das sequences)
-- =====================================================================

INSERT INTO setor_subsistema (nome, descricao) VALUES
    ('Chassi',     'Estrutura tubular e fixações'),
    ('Suspensão',  'Braços, mangas de eixo e amortecedores'),
    ('Powertrain', 'Motor, transmissão e diferencial');

INSERT INTO operador_membro (nome, email, funcao, id_setor) VALUES
    ('Ana Souza',   'ana.souza@equipe.com',   'Soldadora',  1),
    ('Bruno Lima',  'bruno.lima@equipe.com',  'Usinagem',   2),
    ('Carla Dias',  'carla.dias@equipe.com',  'Montagem',   3),
    ('Diego Alves', 'diego.alves@equipe.com', 'Torneiro',   1);

INSERT INTO material (nome, unidade, saldo_estoque, estoque_minimo) VALUES
    ('Tubo aço 4130',        'm',  50, 10),
    ('Chapa alumínio 6061',  'kg', 30,  5),
    ('Barra aço 1045',       'kg', 40,  8),
    ('Eletrodo ER70S-6',     'kg',  5,  2),
    ('Barra alumínio 7075',  'kg', 12,  3);

INSERT INTO peca (codigo, nome, descricao, status, id_setor) VALUES
    ('CH-001', 'Barra anti-intrusão',       'Proteção lateral do cockpit',  'ATIVA',   1),
    ('CH-002', 'Suporte do motor',          'Fixação do motor ao chassi',   'ATIVA',   1),
    ('SU-001', 'Manga de eixo',             'Usinada em alumínio 7075',     'ATIVA',   2),
    ('SU-002', 'Braço A superior',          'Tubo 4130 soldado',            'ATIVA',   2),
    ('PT-001', 'Flange do diferencial',     'Usinada em aço 1045',          'ATIVA',   3),
    ('PT-002', 'Suporte de coxim antigo',   'Projeto descontinuado',        'INATIVA', 3);

-- Ordem 1: concluída (Ana, CH-001, 2 un, 6 m de tubo)
INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade) VALUES (1, 1, 2);
INSERT INTO consumo_material VALUES (1, 1, 6);
UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO', data_inicio    = '2026-11-20 08:00' WHERE id_ordem = 1;
UPDATE ordem_fabricacao SET status = 'CONCLUIDA',   data_conclusao = '2026-11-20 14:30' WHERE id_ordem = 1;

-- Ordem 2: concluída (Bruno, SU-001, 4 un, 4 kg de alumínio 7075)
INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade) VALUES (3, 2, 4);
INSERT INTO consumo_material VALUES (2, 5, 4);
UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO', data_inicio    = '2026-11-25 09:00' WHERE id_ordem = 2;
UPDATE ordem_fabricacao SET status = 'CONCLUIDA',   data_conclusao = '2026-11-26 11:15' WHERE id_ordem = 2;

-- Ordem 3: em produção (Bruno, SU-002, 2 un, 4 m de tubo)
INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade) VALUES (4, 2, 2);
INSERT INTO consumo_material VALUES (3, 1, 4);
UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO', data_inicio = '2026-12-01 10:00' WHERE id_ordem = 3;

-- Ordem 4: aberta (Carla, PT-001, 1 un, 3 kg de aço 1045)
INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade) VALUES (5, 3, 1);
INSERT INTO consumo_material VALUES (4, 3, 3);

-- Ordem 5: aberta (Diego, CH-002, 3 un, 5 kg de chapa 6061)
INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade) VALUES (2, 4, 3);
INSERT INTO consumo_material VALUES (5, 2, 5);
