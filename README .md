# Controle de Manufatura e Ordens de Fabricação

Sistema de linha de comando (Python) com banco PostgreSQL para controlar peças, ordens de
fabricação e o estoque de matéria-prima de uma oficina / equipe de projeto.

**Disciplina:** Tópicos em Bancos de Dados e Engenharia de Software (UFSCar - 2026.2)

**Grupo:**
- Bernardo Orsi Jacyntho - RA: 820573
- Luis Felipe Rodrigues Balduino da Silva - RA: 828544
- Otávio Seghessi Antonio - RA: PREENCHER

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

| Item | Versão |
|---|---|
| Sistema operacional | Windows 11 PREENCHER_VERSAO (confirme com `winver`) |
| PostgreSQL | 16.16 (`psql --version`) |
| Python | 3.15.2 (`python --version`) |
| psycopg2-binary / python-dotenv | conforme `requirements.txt` |

## Pré-requisitos

Antes de começar, instale:
- **Git**
- **PostgreSQL 16** (anote a senha do usuário `postgres` definida na instalação)
- **Python 3**

Confira no terminal:
```bash
git --version
psql --version
python --version        # Linux/macOS: python3 --version
```

Se o `psql` não for reconhecido no **Windows**, adicione a pasta `bin` do PostgreSQL ao PATH
(ajuste o número da versão se necessário):
```powershell
$env:Path += ";C:\Program Files\PostgreSQL\16\bin"
```
Isso vale só para a janela atual do terminal. Para tornar permanente, adicione a pasta
às variáveis de ambiente do Windows.

> Os comandos abaixo são mostrados para **PowerShell (Windows)** e **Bash (Linux/macOS)**.
> Onde não há diferença, o comando é o mesmo.

## Como executar (do zero)

### 1. Obter o projeto
```bash
git clone https://github.com/luisbalduino-hub/oficina-manufatura.git
cd oficina-manufatura
```

### 2. Criar o banco e rodar os scripts (nesta ordem)

**Windows (PowerShell):** defina antes a codificação, para os acentos não quebrarem:
```powershell
$env:PGCLIENTENCODING = "UTF8"
```

Opcional: para não digitar a senha a cada comando, defina-a na sessão atual:
```powershell
$env:PGPASSWORD = "sua_senha"        # Linux/macOS: export PGPASSWORD="sua_senha"
```

Rode um comando por vez, nesta ordem:
```bash
psql -U postgres -c "CREATE DATABASE oficina;"
psql -U postgres -d oficina -f sql/01_schema.sql
psql -U postgres -d oficina -f sql/02_regras.sql
psql -U postgres -d oficina -f sql/03_dados.sql
```

> **Linux (Ubuntu):** se aparecer `Peer authentication failed`, acrescente `-h localhost`
> aos comandos (ex.: `psql -h localhost -U postgres -d oficina -f sql/01_schema.sql`)
> ou use `sudo -u postgres psql ...`.

Os scripts precisam rodar **uma única vez**, nessa ordem. Rodá-los de novo gera erros do tipo
`already exists`. Para recomeçar do zero, apague o banco e repita o passo 2:
```bash
psql -U postgres -c "DROP DATABASE oficina;"
```
Se o `DROP` disser que o banco está em uso, feche o pgAdmin e qualquer outro terminal
conectado ao `oficina`.

### 3. Configurar a conexão
Copie `.env.example` para `.env` e preencha com os dados do seu PostgreSQL
(host, porta, nome do banco `oficina`, usuário e senha). As variáveis esperadas estão
listadas no próprio `.env.example`. O `.env` não vai para o GitHub.

```powershell
copy .env.example .env        # PowerShell
notepad .env
```
```bash
cp .env.example .env          # Linux/macOS
```

### 4. Instalar dependências
```powershell
python -m venv venv
venv\Scripts\activate         # PowerShell
pip install -r requirements.txt
```
```bash
python3 -m venv venv
source venv/bin/activate      # Linux/macOS
pip install -r requirements.txt
```

> **PowerShell:** se `activate` for bloqueado com o erro de "execução de scripts desabilitada",
> rode `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` e tente de novo.
> Quando o venv estiver ativo, `(venv)` aparece no início da linha.

### 5. Executar a aplicação
```bash
python app/main.py
```

### 6. (Opcional) Testar as regras do banco
```bash
psql -U postgres -d oficina -f sql/04_testes.sql
```
Cada teste imprime `[Tn] OK` ou `[Tn] FALHOU`. O script termina em `ROLLBACK` e não altera os dados.

## Problemas comuns

| Erro | Causa e solução |
|---|---|
| `psql` não é reconhecido | PostgreSQL fora do PATH. Veja os pré-requisitos. |
| `autenticação do tipo senha falhou` | Senha do usuário `postgres` incorreta. |
| `database "oficina" already exists` | O banco já foi criado. Pule o `CREATE DATABASE` ou apague o banco antes. |
| `already exists` ao rodar os scripts | Os scripts já foram executados. Apague o banco e recomece. |
| `could not connect to server` | O serviço do PostgreSQL não está rodando. No Windows, abra `services.msc` e inicie o serviço "postgresql". |
| Acentos quebrados | Defina `PGCLIENTENCODING=UTF8` (veja o passo 2). |
| Erro ao importar `psycopg2` ou `dotenv` | O venv não está ativo ou o `pip install` não terminou. |
| `pip install` falha em `psycopg2-binary` | A versão do Python pode ser nova demais para ter pacote pronto. Use uma versão estável (3.12 ou 3.13). |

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
