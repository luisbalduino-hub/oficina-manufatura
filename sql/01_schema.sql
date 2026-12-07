-- =====================================================================
-- 01_schema.sql  |  DDL: tabelas, chaves, restrições e views
-- Banco: PostgreSQL | Executar ANTES dos demais scripts
-- =====================================================================

CREATE TABLE setor_subsistema (
    id_setor   SERIAL       PRIMARY KEY,
    nome       VARCHAR(80)  NOT NULL UNIQUE,
    descricao  TEXT
);

CREATE TABLE operador_membro (
    id_operador SERIAL       PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL,
    email       VARCHAR(120) UNIQUE,
    funcao      VARCHAR(60),
    id_setor    INT          NOT NULL
                REFERENCES setor_subsistema (id_setor) ON DELETE RESTRICT
);

CREATE TABLE peca (
    id_peca    SERIAL       PRIMARY KEY,
    codigo     VARCHAR(20)  NOT NULL UNIQUE,
    nome       VARCHAR(100) NOT NULL,
    descricao  TEXT,
    status     VARCHAR(10)  NOT NULL DEFAULT 'ATIVA'
               CHECK (status IN ('ATIVA', 'INATIVA')),
    id_setor   INT          NOT NULL
               REFERENCES setor_subsistema (id_setor) ON DELETE CASCADE
    -- CASCADE: ao excluir um setor (permitido só sem peças ATIVAS, ver trigger),
    -- as peças INATIVAS dele são removidas junto.
);

CREATE TABLE material (
    id_material    SERIAL        PRIMARY KEY,
    nome           VARCHAR(100)  NOT NULL UNIQUE,
    unidade        VARCHAR(10)   NOT NULL,
    saldo_estoque  NUMERIC(12,3) NOT NULL DEFAULT 0 CHECK (saldo_estoque >= 0),
    estoque_minimo NUMERIC(12,3) NOT NULL DEFAULT 0 CHECK (estoque_minimo >= 0)
);

CREATE TABLE ordem_fabricacao (
    id_ordem       SERIAL      PRIMARY KEY,
    id_peca        INT         NOT NULL REFERENCES peca (id_peca) ON DELETE RESTRICT,
    id_operador    INT         NOT NULL REFERENCES operador_membro (id_operador) ON DELETE RESTRICT,
    quantidade     INT         NOT NULL CHECK (quantidade > 0),
    status         VARCHAR(12) NOT NULL DEFAULT 'ABERTA'
                   CHECK (status IN ('ABERTA', 'EM_PRODUCAO', 'CONCLUIDA', 'CANCELADA')),
    data_abertura  TIMESTAMP   NOT NULL DEFAULT now(),
    data_inicio    TIMESTAMP,
    data_conclusao TIMESTAMP,
    CONSTRAINT ck_conclusao_exige_inicio
        CHECK (data_conclusao IS NULL OR data_inicio IS NOT NULL),
    CONSTRAINT ck_conclusao_apos_inicio
        CHECK (data_conclusao IS NULL OR data_conclusao >= data_inicio)
);

-- Tabela associativa N:M entre ordem_fabricacao e material
-- quantidade_consumida = quantidade TOTAL do material usada na ordem
CREATE TABLE consumo_material (
    id_ordem             INT           NOT NULL
                         REFERENCES ordem_fabricacao (id_ordem) ON DELETE CASCADE,
    id_material          INT           NOT NULL
                         REFERENCES material (id_material) ON DELETE RESTRICT,
    quantidade_consumida NUMERIC(12,3) NOT NULL CHECK (quantidade_consumida > 0),
    PRIMARY KEY (id_ordem, id_material)
);

CREATE INDEX idx_ordem_status   ON ordem_fabricacao (status);
CREATE INDEX idx_ordem_peca     ON ordem_fabricacao (id_peca);
CREATE INDEX idx_ordem_operador ON ordem_fabricacao (id_operador);
CREATE INDEX idx_peca_setor     ON peca (id_setor);

-- ---------------------------------------------------------------------
-- Views de consulta
-- ---------------------------------------------------------------------
CREATE VIEW vw_fila_ordens AS
SELECT o.id_ordem,
       p.codigo        AS codigo_peca,
       p.nome          AS peca,
       s.nome          AS setor,
       op.nome         AS operador,
       o.quantidade,
       o.status,
       o.data_abertura,
       o.data_inicio,
       o.data_conclusao,
       CASE WHEN o.data_conclusao IS NOT NULL
            THEN date_trunc('second', o.data_conclusao - o.data_inicio)
       END             AS tempo_fabricacao
FROM ordem_fabricacao o
JOIN peca p              ON p.id_peca = o.id_peca
JOIN setor_subsistema s  ON s.id_setor = p.id_setor
JOIN operador_membro op  ON op.id_operador = o.id_operador;

CREATE VIEW vw_materiais_criticos AS
SELECT id_material, nome, unidade, saldo_estoque, estoque_minimo
FROM material
WHERE saldo_estoque <= estoque_minimo;
