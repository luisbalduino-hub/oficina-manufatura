"""Conexão com o PostgreSQL. Credenciais vêm de variáveis de ambiente / arquivo .env."""
import os
from contextlib import contextmanager

import psycopg2
from dotenv import load_dotenv

load_dotenv()


def conectar():
    return psycopg2.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=os.getenv("DB_PORT", "5432"),
        dbname=os.getenv("DB_NAME", "oficina"),
        user=os.getenv("DB_USER", "postgres"),
        password=os.getenv("DB_PASSWORD", ""),
    )


@contextmanager
def transacao():
    """Abre uma transação: faz commit se tudo der certo, rollback se der erro."""
    conn = conectar()
    try:
        with conn.cursor() as cur:
            yield cur
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def consultar(sql, params=None):
    """Executa um SELECT e devolve (nomes_das_colunas, linhas)."""
    with transacao() as cur:
        cur.execute(sql, params)
        colunas = [d[0] for d in cur.description]
        return colunas, cur.fetchall()
