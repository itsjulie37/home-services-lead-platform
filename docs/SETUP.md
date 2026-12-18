# Local Setup

## 1. Tools

| Tool | Version used | Needed for | Check |
|---|---|---|---|
| Git | 2.52.0 | Version control | `git --version` |
| Node.js + npm | 26.13.0 / 11.20.0 | Backend + frontend (Phase 3+) | `node -v`, `npm.cmd -v` |
| VS Code | latest | Editor, terminal, Git | — |
| SQL Server Express | 2025 (17.0.1000.7), instance `SQLEXPRESS` | Database engine | `SELECT @@VERSION;` in SSMS |
| SSMS | 22 | Run and manage SQL scripts | — |
| Postman | latest | API testing (Phase 3) | — |

Recommended VS Code extensions: **SQL Server (mssql)**, **GitLens**, **ESLint**, **Prettier**.

## 2. Clone

```powershell
cd C:\Users\<you>\Documents
git clone https://github.com/itsjulie37/home-services-lead-platform.git
cd home-services-lead-platform
code .
```

## 3. Build the database (SSMS 22)

1. Connect to `localhost\SQLEXPRESS` with Windows Authentication.
2. **File → Open → File…** → `database\run_all.sql`.
3. **Query → SQLCMD Mode** (must be checked).
4. Edit the `RepoPath` line if your clone is in a different folder.
5. Press **F5**. Expected last message: `=== Home_leads is ready ...`.
6. Refresh **Databases** in Object Explorer: `Home_leads` appears.

## 4. Run the tests

Open `database\tests\verify_database.sql` and press **F5** (SQLCMD mode not needed).
Scroll to the last two result grids: every row should say **PASS**, and the summary should show **Failed = 0**.

## 5. Explore

`database\queries\portfolio_queries.sql` has 10 business questions. Select one block and press **F5**.

## 6. Daily Git workflow

SSMS edits the `.sql` files; Git (from the VS Code terminal or Source Control panel) saves the history:

```powershell
git status                          # what changed?
git add database/schema/01_tables.sql
git commit -m "feat(db): add contractor service areas"
git push
```

Commit small, meaningful steps with clear messages (`feat`, `fix`, `docs`, `test`, `refactor`).
