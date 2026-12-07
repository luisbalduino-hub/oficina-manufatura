"""Controle de Manufatura e Ordens de Fabricação - aplicação de linha de comando."""
from decimal import Decimal, InvalidOperation

import psycopg2

from db import consultar, transacao


# ----------------------------------------------------------------------
# Utilitários de entrada e saída
# ----------------------------------------------------------------------
def ler_texto(msg, obrigatorio=True):
    while True:
        valor = input(msg).strip()
        if valor or not obrigatorio:
            return valor
        print("  Campo obrigatório.")


def ler_int(msg, minimo=1):
    while True:
        try:
            valor = int(input(msg).strip())
        except ValueError:
            print("  Digite um número inteiro.")
            continue
        if valor < minimo:
            print(f"  O valor mínimo é {minimo}.")
            continue
        return valor


def ler_decimal(msg, permite_zero=False):
    while True:
        try:
            valor = Decimal(input(msg).strip().replace(",", "."))
        except InvalidOperation:
            print("  Digite um número válido (ex.: 12,5).")
            continue
        if valor < 0 or (valor == 0 and not permite_zero):
            print("  O valor deve ser positivo.")
            continue
        return valor


def mostrar(sql, params=None, vazio="Nenhum registro encontrado."):
    colunas, linhas = consultar(sql, params)
    if not linhas:
        print(vazio)
        return
    textos = [["" if v is None else str(v) for v in linha] for linha in linhas]
    larguras = [max(len(c), *(len(t[i]) for t in textos)) for i, c in enumerate(colunas)]
    print(" | ".join(c.ljust(larguras[i]) for i, c in enumerate(colunas)))
    print("-+-".join("-" * w for w in larguras))
    for t in textos:
        print(" | ".join(v.ljust(larguras[i]) for i, v in enumerate(t)))


# ----------------------------------------------------------------------
# Setores
# ----------------------------------------------------------------------
def listar_setores():
    mostrar("""
        SELECT s.id_setor, s.nome, s.descricao,
               COUNT(p.id_peca) FILTER (WHERE p.status = 'ATIVA') AS pecas_ativas
        FROM setor_subsistema s
        LEFT JOIN peca p ON p.id_setor = s.id_setor
        GROUP BY s.id_setor
        ORDER BY s.id_setor""")


def cadastrar_setor():
    nome = ler_texto("Nome do setor: ")
    descricao = ler_texto("Descrição (opcional): ", obrigatorio=False) or None
    with transacao() as cur:
        cur.execute("INSERT INTO setor_subsistema (nome, descricao) VALUES (%s, %s)",
                    (nome, descricao))
    print("Setor cadastrado.")


def excluir_setor():
    listar_setores()
    id_setor = ler_int("ID do setor a excluir: ")
    with transacao() as cur:
        cur.execute("DELETE FROM setor_subsistema WHERE id_setor = %s", (id_setor,))
        if cur.rowcount == 0:
            print("Setor não encontrado.")
            return
    print("Setor excluído.")


# ----------------------------------------------------------------------
# Operadores
# ----------------------------------------------------------------------
def listar_operadores():
    mostrar("""
        SELECT o.id_operador, o.nome, o.email, o.funcao, s.nome AS setor
        FROM operador_membro o
        JOIN setor_subsistema s ON s.id_setor = o.id_setor
        ORDER BY o.id_operador""")


def cadastrar_operador():
    listar_setores()
    nome = ler_texto("Nome: ")
    email = ler_texto("E-mail (opcional): ", obrigatorio=False) or None
    funcao = ler_texto("Função (opcional): ", obrigatorio=False) or None
    id_setor = ler_int("ID do setor: ")
    with transacao() as cur:
        cur.execute("""INSERT INTO operador_membro (nome, email, funcao, id_setor)
                       VALUES (%s, %s, %s, %s)""", (nome, email, funcao, id_setor))
    print("Operador cadastrado.")


# ----------------------------------------------------------------------
# Peças
# ----------------------------------------------------------------------
def listar_pecas():
    mostrar("""
        SELECT p.id_peca, p.codigo, p.nome, p.status, s.nome AS setor
        FROM peca p
        JOIN setor_subsistema s ON s.id_setor = p.id_setor
        ORDER BY p.id_peca""")


def cadastrar_peca():
    listar_setores()
    codigo = ler_texto("Código da peça (ex.: CH-003): ").upper()
    nome = ler_texto("Nome: ")
    descricao = ler_texto("Descrição (opcional): ", obrigatorio=False) or None
    id_setor = ler_int("ID do setor: ")
    with transacao() as cur:
        cur.execute("""INSERT INTO peca (codigo, nome, descricao, id_setor)
                       VALUES (%s, %s, %s, %s)""", (codigo, nome, descricao, id_setor))
    print("Peça cadastrada (status ATIVA).")


def alterar_status_peca():
    listar_pecas()
    id_peca = ler_int("ID da peça: ")
    novo = ler_texto("Novo status (ATIVA/INATIVA): ").upper()
    with transacao() as cur:
        cur.execute("UPDATE peca SET status = %s WHERE id_peca = %s", (novo, id_peca))
        if cur.rowcount == 0:
            print("Peça não encontrada.")
            return
    print("Status atualizado.")


# ----------------------------------------------------------------------
# Materiais
# ----------------------------------------------------------------------
def listar_materiais():
    mostrar("""SELECT id_material, nome, unidade, saldo_estoque, estoque_minimo
               FROM material ORDER BY id_material""")


def cadastrar_material():
    nome = ler_texto("Nome do material: ")
    unidade = ler_texto("Unidade (kg, m, un...): ")
    saldo = ler_decimal("Saldo inicial: ", permite_zero=True)
    minimo = ler_decimal("Estoque mínimo: ", permite_zero=True)
    with transacao() as cur:
        cur.execute("""INSERT INTO material (nome, unidade, saldo_estoque, estoque_minimo)
                       VALUES (%s, %s, %s, %s)""", (nome, unidade, saldo, minimo))
    print("Material cadastrado.")


def repor_estoque():
    listar_materiais()
    id_material = ler_int("ID do material: ")
    qtd = ler_decimal("Quantidade a adicionar: ")
    with transacao() as cur:
        cur.execute("""UPDATE material SET saldo_estoque = saldo_estoque + %s
                       WHERE id_material = %s""", (qtd, id_material))
        if cur.rowcount == 0:
            print("Material não encontrado.")
            return
    print("Estoque atualizado.")


def materiais_criticos():
    mostrar("SELECT * FROM vw_materiais_criticos ORDER BY nome",
            vazio="Nenhum material abaixo do estoque mínimo.")


# ----------------------------------------------------------------------
# Ordens de fabricação
# ----------------------------------------------------------------------
def abrir_ordem():
    mostrar("SELECT id_peca, codigo, nome FROM peca WHERE status = 'ATIVA' ORDER BY id_peca")
    id_peca = ler_int("ID da peça: ")
    listar_operadores()
    id_operador = ler_int("ID do operador: ")
    quantidade = ler_int("Quantidade de peças a fabricar: ")

    print("\nMateriais disponíveis:")
    listar_materiais()
    materiais = {}
    while True:
        entrada = input("ID do material a consumir (ENTER para terminar): ").strip()
        if not entrada:
            break
        if not entrada.isdigit():
            print("  Digite um ID numérico.")
            continue
        materiais[int(entrada)] = ler_decimal("  Quantidade total consumida: ")
    if not materiais:
        print("Informe ao menos um material.")
        return

    # Ordem e materiais entram na MESMA transação: se o saldo for insuficiente,
    # o banco rejeita e nada é gravado.
    with transacao() as cur:
        cur.execute("""INSERT INTO ordem_fabricacao (id_peca, id_operador, quantidade)
                       VALUES (%s, %s, %s) RETURNING id_ordem""",
                    (id_peca, id_operador, quantidade))
        id_ordem = cur.fetchone()[0]
        for id_material, qtd in materiais.items():
            cur.execute("""INSERT INTO consumo_material (id_ordem, id_material, quantidade_consumida)
                           VALUES (%s, %s, %s)""", (id_ordem, id_material, qtd))
    print(f"Ordem {id_ordem} aberta.")


def _mudar_status(novo_status, status_permitidos, mensagem):
    """Lista só as ordens que podem receber a mudança e aplica o novo status."""
    mostrar("SELECT * FROM vw_fila_ordens WHERE status = ANY(%s) ORDER BY id_ordem",
            (list(status_permitidos),),
            vazio=f"Não há ordens com status {' ou '.join(status_permitidos)}.")
    id_ordem = ler_int("ID da ordem: ")
    with transacao() as cur:
        cur.execute("SELECT status FROM ordem_fabricacao WHERE id_ordem = %s FOR UPDATE",
                    (id_ordem,))
        linha = cur.fetchone()
        if linha is None:
            print("Ordem não encontrada.")
            return
        if linha[0] == novo_status:
            print(f"A ordem {id_ordem} já está {novo_status}. Nada foi alterado.")
            return
        cur.execute("UPDATE ordem_fabricacao SET status = %s WHERE id_ordem = %s",
                    (novo_status, id_ordem))
    print(mensagem)


def iniciar_ordem():
    _mudar_status("EM_PRODUCAO", ["ABERTA"], "Ordem iniciada (data de início registrada).")


def concluir_ordem():
    _mudar_status("CONCLUIDA", ["EM_PRODUCAO"],
                  "Ordem concluída: data registrada e estoque baixado.")


def cancelar_ordem():
    _mudar_status("CANCELADA", ["ABERTA", "EM_PRODUCAO"], "Ordem cancelada.")


def listar_fila():
    filtro = ler_texto("Filtrar por status (ABERTA/EM_PRODUCAO/CONCLUIDA/CANCELADA, ENTER = todos): ",
                       obrigatorio=False).upper()
    if filtro:
        mostrar("SELECT * FROM vw_fila_ordens WHERE status = %s ORDER BY id_ordem", (filtro,))
    else:
        mostrar("SELECT * FROM vw_fila_ordens ORDER BY id_ordem")


def ver_materiais_da_ordem():
    id_ordem = ler_int("ID da ordem: ")
    mostrar("""
        SELECT m.nome AS material, c.quantidade_consumida, m.unidade
        FROM consumo_material c
        JOIN material m ON m.id_material = c.id_material
        WHERE c.id_ordem = %s""", (id_ordem,), vazio="Ordem sem materiais ou inexistente.")


def rastreabilidade():
    mostrar("""
        SELECT codigo_peca, peca, operador, quantidade, data_inicio,
               data_conclusao, tempo_fabricacao
        FROM vw_fila_ordens
        WHERE status = 'CONCLUIDA'
        ORDER BY data_conclusao""", vazio="Nenhuma ordem concluída ainda.")


# ----------------------------------------------------------------------
# Menus
# ----------------------------------------------------------------------
MENUS = {
    "Setores / Subsistemas": [
        ("Listar", listar_setores), ("Cadastrar", cadastrar_setor), ("Excluir", excluir_setor)],
    "Operadores / Membros": [
        ("Listar", listar_operadores), ("Cadastrar", cadastrar_operador)],
    "Peças": [
        ("Listar", listar_pecas), ("Cadastrar", cadastrar_peca),
        ("Ativar / inativar", alterar_status_peca)],
    "Materiais e estoque": [
        ("Listar", listar_materiais), ("Cadastrar", cadastrar_material),
        ("Repor estoque", repor_estoque), ("Materiais abaixo do mínimo", materiais_criticos)],
    "Ordens de fabricação": [
        ("Abrir ordem", abrir_ordem), ("Iniciar ordem", iniciar_ordem),
        ("Concluir ordem (baixa estoque)", concluir_ordem), ("Cancelar ordem", cancelar_ordem),
        ("Fila de ordens", listar_fila), ("Materiais de uma ordem", ver_materiais_da_ordem),
        ("Rastreabilidade e tempo de fabricação", rastreabilidade)],
}


def executar_seguro(funcao):
    try:
        funcao()
    except psycopg2.Error as erro:
        mensagem = getattr(getattr(erro, "diag", None), "message_primary", None) or str(erro)
        print(f"\n  ERRO: {mensagem.strip()}")


def submenu(titulo, opcoes):
    while True:
        print(f"\n=== {titulo} ===")
        for i, (rotulo, _) in enumerate(opcoes, 1):
            print(f"{i}. {rotulo}")
        print("0. Voltar")
        escolha = input("Opção: ").strip()
        if escolha == "0":
            return
        if escolha.isdigit() and 1 <= int(escolha) <= len(opcoes):
            print()
            executar_seguro(opcoes[int(escolha) - 1][1])
        else:
            print("Opção inválida.")


def main():
    titulos = list(MENUS)
    while True:
        print("\n===== CONTROLE DE MANUFATURA =====")
        for i, titulo in enumerate(titulos, 1):
            print(f"{i}. {titulo}")
        print("0. Sair")
        escolha = input("Opção: ").strip()
        if escolha == "0":
            print("Até logo!")
            return
        if escolha.isdigit() and 1 <= int(escolha) <= len(titulos):
            submenu(titulos[int(escolha) - 1], MENUS[titulos[int(escolha) - 1]])
        else:
            print("Opção inválida.")


if __name__ == "__main__":
    main()
