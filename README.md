# Controle de Manufatura e Ordens de Fabricação

Sistema de linha de comando (Python) com banco PostgreSQL para controlar peças, ordens de
fabricação e o estoque de matéria-prima de uma oficina / equipe de projeto.

**Disciplina:** Tópicos em Bancos de Dados e Engenharia de Software (UFSCar - 2026)

**Grupo:** 
- Bernardo Orsi Jacyntho 
- Luis Felipe Rodrigues Balduino da Silva
- Otávio Seghessi Antonio

**Repositório do projeto:** [oficina-manufatura no GitHub](https://github.com/luisbalduino-hub/oficina-manufatura)

## Funcionalidades
- Cadastro de setores/subsistemas, operadores/membros, peças e materiais
- Abertura de ordens de fabricação com os materiais que serão consumidos
- Ciclo de vida da ordem: `ABERTA → EM_PRODUCAO → CONCLUIDA` (ou `CANCELADA`)
- Baixa automática de estoque ao concluir a ordem
- Fila de ordens, materiais abaixo do mínimo e rastreabilidade (quem fez cada peça e em quanto tempo)

## Regras de negócio (implementadas no banco, em `sql/02_regras.sql`)
1. Não é possível abrir nem concluir ordem se o saldo do material for insuficiente.
2. Não é possível excluir setor que tenha peças ativas.
3. Datas de início e conclusão são registradas; o tempo real de fabricação é `conclusão - início`.
4. O saldo de estoque nunca fica negativo (`CHECK`).
5. Só se abre ordem para peça ativa; ordens finalizadas não mudam de status.

## Ambiente de desenvolvimento e testes
> Preencher com os dados reais da sua máquina antes de entregar.

| Item | Versão |
|---|---|
| Sistema operacional | _ex.: Windows 11 23H2 ou Ubuntu 24.04_ |
| PostgreSQL | _ex.: 16.x (`psql --version`)_ |
| Python | _ex.: 3.12 (`python --version`)_ |
| psycopg2-binary / python-dotenv | conforme `requirements.txt` |

## Como executar (do zero)

### 1. Obter o projeto
```bash
git clone https://github.com/luisbalduino-hub/oficina-manufatura.git
cd oficina-manufatura
```

### 2. Criar o banco e rodar os scripts (nesta ordem)
```bash
psql -U postgres -c "CREATE DATABASE oficina;"
psql -U postgres -d oficina -f sql/01_schema.sql
psql -U postgres -d oficina -f sql/02_regras.sql
psql -U postgres -d oficina -f sql/03_dados.sql
```
Os scripts precisam rodar uma única vez, nessa ordem. Para recomeçar:
`DROP DATABASE oficina;` e repita o passo 2.

> **Windows:** se aparecerem acentos quebrados, rode `set PGCLIENTENCODING=UTF8` no terminal antes do `psql`.

### 3. Configurar a conexão
Copie `.env.example` para `.env` e preencha a senha do seu PostgreSQL (o `.env` não vai para o GitHub):
```bash
cp .env.example .env          # Windows: copy .env.example .env
```

### 4. Instalar dependências
```bash
python -m venv venv
source venv/bin/activate      # Windows: venv\Scripts\activate
pip install -r requirements.txt
```

### 5. Executar a aplicação
```bash
python app/main.py
```

### 6. (Opcional) Testar as regras do banco
```bash
psql -U postgres -d oficina -f sql/04_testes.sql
```
Cada teste imprime `[Tn] OK` ou `[Tn] FALHOU`. O script termina em `ROLLBACK` e não altera os dados.

## Estrutura do repositório
```
sql/01_schema.sql   tabelas, chaves, restrições e views (DDL)
sql/02_regras.sql   funções e triggers com as regras de negócio
sql/03_dados.sql    dados iniciais de teste (DML)
sql/04_testes.sql   testes automatizados das regras
app/db.py           conexão e transações
app/main.py         menus e operações da aplicação
docs/               documentação em PDF e diagramas
```
