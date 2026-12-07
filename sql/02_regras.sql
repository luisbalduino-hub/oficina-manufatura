-- =====================================================================
-- 02_regras.sql  |  Regras de negócio (funções e triggers PL/pgSQL)
-- Executar DEPOIS do 01_schema.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- RN: só abrir ordem para peça ATIVA e sempre com status ABERTA
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_valida_abertura_ordem() RETURNS trigger AS $$
DECLARE
    v_status_peca VARCHAR(10);
BEGIN
    IF NEW.status <> 'ABERTA' THEN
        RAISE EXCEPTION 'Toda ordem deve ser criada com status ABERTA (recebido: %)', NEW.status;
    END IF;

    SELECT status INTO v_status_peca FROM peca WHERE id_peca = NEW.id_peca;
    IF v_status_peca IS DISTINCT FROM 'ATIVA' THEN
        RAISE EXCEPTION 'Não é possível abrir ordem para peça inativa ou inexistente (id_peca=%)', NEW.id_peca;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_valida_abertura_ordem
BEFORE INSERT ON ordem_fabricacao
FOR EACH ROW EXECUTE FUNCTION fn_valida_abertura_ordem();

-- ---------------------------------------------------------------------
-- RN: impedir ABERTURA com saldo insuficiente.
-- Ao vincular um material à ordem, o saldo atual precisa cobrir a quantidade.
-- Materiais só podem ser alterados em ordens ABERTAS.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_valida_consumo() RETURNS trigger AS $$
DECLARE
    v_status_ordem VARCHAR(12);
    v_nome         VARCHAR(100);
    v_saldo        NUMERIC(12,3);
BEGIN
    SELECT status INTO v_status_ordem FROM ordem_fabricacao WHERE id_ordem = NEW.id_ordem;
    IF v_status_ordem IS DISTINCT FROM 'ABERTA' THEN
        RAISE EXCEPTION 'Materiais só podem ser vinculados a ordens ABERTAS (status atual: %)', v_status_ordem;
    END IF;

    SELECT nome, saldo_estoque INTO v_nome, v_saldo
    FROM material WHERE id_material = NEW.id_material;

    IF v_saldo < NEW.quantidade_consumida THEN
        RAISE EXCEPTION 'Saldo insuficiente de "%": disponível %, necessário %',
            v_nome, v_saldo, NEW.quantidade_consumida;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_valida_consumo
BEFORE INSERT OR UPDATE ON consumo_material
FOR EACH ROW EXECUTE FUNCTION fn_valida_consumo();

-- ---------------------------------------------------------------------
-- RN: ciclo de vida da ordem, datas e baixa de estoque na CONCLUSÃO.
--   ABERTA -> EM_PRODUCAO (grava data_inicio)
--   EM_PRODUCAO -> CONCLUIDA (revalida saldo, baixa estoque, grava data_conclusao)
--   ABERTA/EM_PRODUCAO -> CANCELADA
-- Como roda no mesmo comando UPDATE, a baixa e a conclusão são atômicas.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_transicao_ordem() RETURNS trigger AS $$
DECLARE
    r RECORD;
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF OLD.status IN ('CONCLUIDA', 'CANCELADA') THEN
        RAISE EXCEPTION 'Ordem % já está finalizada (%) e não pode mudar de status',
            OLD.id_ordem, OLD.status;
    END IF;

    IF NEW.status = 'EM_PRODUCAO' THEN
        -- OLD.status só pode ser ABERTA aqui
        NEW.data_inicio := COALESCE(NEW.data_inicio, clock_timestamp());

    ELSIF NEW.status = 'CONCLUIDA' THEN
        IF OLD.status <> 'EM_PRODUCAO' THEN
            RAISE EXCEPTION 'Só é possível concluir ordem EM_PRODUCAO (status atual: %)', OLD.status;
        END IF;

        FOR r IN
            SELECT c.id_material, c.quantidade_consumida, m.nome, m.saldo_estoque
            FROM consumo_material c
            JOIN material m ON m.id_material = c.id_material
            WHERE c.id_ordem = NEW.id_ordem
            ORDER BY c.id_material
            FOR UPDATE OF m
        LOOP
            IF r.saldo_estoque < r.quantidade_consumida THEN
                RAISE EXCEPTION 'Saldo insuficiente de "%" para concluir a ordem %: disponível %, necessário %',
                    r.nome, NEW.id_ordem, r.saldo_estoque, r.quantidade_consumida;
            END IF;

            UPDATE material
               SET saldo_estoque = saldo_estoque - r.quantidade_consumida
             WHERE id_material = r.id_material;
        END LOOP;

        NEW.data_conclusao := COALESCE(NEW.data_conclusao, clock_timestamp());

    ELSIF NEW.status = 'ABERTA' THEN
        RAISE EXCEPTION 'Não é possível voltar uma ordem para ABERTA';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_transicao_ordem
BEFORE UPDATE ON ordem_fabricacao
FOR EACH ROW EXECUTE FUNCTION fn_transicao_ordem();

-- ---------------------------------------------------------------------
-- RN: bloquear exclusão de setor que possua peças ATIVAS
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_bloqueia_exclusao_setor() RETURNS trigger AS $$
DECLARE
    v_qtd INT;
BEGIN
    SELECT COUNT(*) INTO v_qtd
    FROM peca
    WHERE id_setor = OLD.id_setor AND status = 'ATIVA';

    IF v_qtd > 0 THEN
        RAISE EXCEPTION 'Setor "%" possui % peça(s) ativa(s) e não pode ser excluído',
            OLD.nome, v_qtd;
    END IF;

    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_bloqueia_exclusao_setor
BEFORE DELETE ON setor_subsistema
FOR EACH ROW EXECUTE FUNCTION fn_bloqueia_exclusao_setor();
