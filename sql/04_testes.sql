-- =====================================================================
-- 04_testes.sql  |  Testes das regras de negócio do banco
-- Executar DEPOIS do 03_dados.sql:
--     psql -U postgres -d oficina -f sql/04_testes.sql
-- Tudo roda dentro de uma transação que termina em ROLLBACK,
-- então o banco fica exatamente como estava. Procure as linhas [Tn].
-- =====================================================================
BEGIN;

-- T1: abertura com saldo insuficiente deve ser bloqueada (RN01)
DO $$
DECLARE v_id INT;
BEGIN
    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'CH-001'),
            (SELECT id_operador FROM operador_membro WHERE email = 'ana.souza@equipe.com'), 1)
    RETURNING id_ordem INTO v_id;
    BEGIN
        INSERT INTO consumo_material
        VALUES (v_id, (SELECT id_material FROM material WHERE nome = 'Eletrodo ER70S-6'), 999);
        RAISE NOTICE '[T1] FALHOU: aceitou consumo acima do saldo';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '[T1] OK  - bloqueado: %', SQLERRM;
    END;
END $$;

-- T2: excluir setor com peças ativas deve ser bloqueado (RN02)
DO $$
BEGIN
    DELETE FROM setor_subsistema WHERE nome = 'Chassi';
    RAISE NOTICE '[T2] FALHOU: excluiu setor com peças ativas';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '[T2] OK  - bloqueado: %', SQLERRM;
END $$;

-- T3: concluir ordem dá baixa automática no estoque
DO $$
DECLARE v_id INT; v_mat INT; v_antes NUMERIC; v_depois NUMERIC;
BEGIN
    SELECT id_material, saldo_estoque INTO v_mat, v_antes
    FROM material WHERE nome = 'Chapa alumínio 6061';

    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'CH-002'),
            (SELECT id_operador FROM operador_membro WHERE email = 'diego.alves@equipe.com'), 1)
    RETURNING id_ordem INTO v_id;

    INSERT INTO consumo_material VALUES (v_id, v_mat, 2);
    UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO' WHERE id_ordem = v_id;
    UPDATE ordem_fabricacao SET status = 'CONCLUIDA'   WHERE id_ordem = v_id;

    SELECT saldo_estoque INTO v_depois FROM material WHERE id_material = v_mat;
    IF v_depois = v_antes - 2 THEN
        RAISE NOTICE '[T3] OK  - saldo foi de % para %', v_antes, v_depois;
    ELSE
        RAISE NOTICE '[T3] FALHOU: saldo antes %, depois % (esperado %)', v_antes, v_depois, v_antes - 2;
    END IF;
END $$;

-- T4: concluir ordem que não foi iniciada deve ser bloqueado
DO $$
DECLARE v_id INT;
BEGIN
    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'CH-001'),
            (SELECT id_operador FROM operador_membro WHERE email = 'ana.souza@equipe.com'), 1)
    RETURNING id_ordem INTO v_id;
    BEGIN
        UPDATE ordem_fabricacao SET status = 'CONCLUIDA' WHERE id_ordem = v_id;
        RAISE NOTICE '[T4] FALHOU: concluiu ordem sem iniciar';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '[T4] OK  - bloqueado: %', SQLERRM;
    END;
END $$;

-- T5: data de conclusão anterior à de início deve ser bloqueada (RN03)
DO $$
DECLARE v_id INT;
BEGIN
    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'CH-001'),
            (SELECT id_operador FROM operador_membro WHERE email = 'ana.souza@equipe.com'), 1)
    RETURNING id_ordem INTO v_id;
    UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO' WHERE id_ordem = v_id;
    BEGIN
        UPDATE ordem_fabricacao
           SET status = 'CONCLUIDA', data_conclusao = now() - INTERVAL '1 day'
         WHERE id_ordem = v_id;
        RAISE NOTICE '[T5] FALHOU: aceitou conclusão antes do início';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '[T5] OK  - bloqueado: %', SQLERRM;
    END;
END $$;

-- T6: abrir ordem para peça inativa deve ser bloqueado
DO $$
BEGIN
    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'PT-002'),
            (SELECT id_operador FROM operador_membro WHERE email = 'carla.dias@equipe.com'), 1);
    RAISE NOTICE '[T6] FALHOU: abriu ordem para peça inativa';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '[T6] OK  - bloqueado: %', SQLERRM;
END $$;

-- T7: saldo caiu depois da abertura -> conclusão deve ser bloqueada (RN01)
DO $$
DECLARE v_id INT; v_mat INT;
BEGIN
    SELECT id_material INTO v_mat FROM material WHERE nome = 'Eletrodo ER70S-6';
    INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
    VALUES ((SELECT id_peca FROM peca WHERE codigo = 'CH-001'),
            (SELECT id_operador FROM operador_membro WHERE email = 'ana.souza@equipe.com'), 1)
    RETURNING id_ordem INTO v_id;
    INSERT INTO consumo_material VALUES (v_id, v_mat, 4);       -- saldo 5: aceito
    UPDATE ordem_fabricacao SET status = 'EM_PRODUCAO' WHERE id_ordem = v_id;
    UPDATE material SET saldo_estoque = 1 WHERE id_material = v_mat;  -- outro uso consumiu o estoque
    BEGIN
        UPDATE ordem_fabricacao SET status = 'CONCLUIDA' WHERE id_ordem = v_id;
        RAISE NOTICE '[T7] FALHOU: concluiu com saldo insuficiente';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '[T7] OK  - bloqueado: %', SQLERRM;
    END;
END $$;

-- T8: setor sem peças ativas pode ser excluído (e suas peças inativas vão junto)
DO $$
DECLARE v_setor INT;
BEGIN
    INSERT INTO setor_subsistema (nome) VALUES ('Setor Teste') RETURNING id_setor INTO v_setor;
    INSERT INTO peca (codigo, nome, status, id_setor) VALUES ('TS-001', 'Peça antiga', 'INATIVA', v_setor);
    DELETE FROM setor_subsistema WHERE id_setor = v_setor;
    IF NOT EXISTS (SELECT 1 FROM setor_subsistema WHERE id_setor = v_setor) THEN
        RAISE NOTICE '[T8] OK  - setor sem peças ativas foi excluído';
    ELSE
        RAISE NOTICE '[T8] FALHOU: setor continua existindo';
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '[T8] FALHOU: %', SQLERRM;
END $$;

-- T9: saldo negativo é impedido pela restrição CHECK (RN04)
DO $$
BEGIN
    UPDATE material SET saldo_estoque = -1 WHERE nome = 'Tubo aço 4130';
    RAISE NOTICE '[T9] FALHOU: aceitou saldo negativo';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '[T9] OK  - bloqueado: %', SQLERRM;
END $$;

-- T10: tempo real de fabricação calculado pela view (ordem 1: 08:00 -> 14:30 = 06:30:00)
DO $$
DECLARE v_tempo INTERVAL;
BEGIN
    SELECT tempo_fabricacao INTO v_tempo FROM vw_fila_ordens WHERE id_ordem = 1;
    IF v_tempo = INTERVAL '6 hours 30 minutes' THEN
        RAISE NOTICE '[T10] OK  - tempo da ordem 1 = %', v_tempo;
    ELSE
        RAISE NOTICE '[T10] FALHOU: tempo = %', v_tempo;
    END IF;
END $$;

ROLLBACK;
