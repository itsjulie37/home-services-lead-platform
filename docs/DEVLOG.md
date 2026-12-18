# Development Log

A running journal: what was built, what went wrong, what I learned. Newest first.

---

## 2026-12-17 · Phase 2 started: database

**Built**
- Database `Home_leads`: 13 tables, indexes, 4 views, 4 stored procedures.
- Synthetic seed data (20 homeowners, 25 leads, 12 contractors) and a 23-check test suite.
- `run_all.sql` to rebuild everything in one step (SSMS SQLCMD mode).

**Decisions** (see DECISIONS.md): D-004 to D-007.

**Learned / notes**
- Foreign keys are not indexed automatically in SQL Server, so I added them by hand.
- A *filtered* unique index can enforce "only one open subscription per contractor" while keeping cancelled history.
- `UPDLOCK, HOLDLOCK` prevents two agents from distributing the same lead at the same time.

**Result:** the full build ran on my local SQL Server 2025 Express (`Home_leads`): all tables, views and procedures created, row counts match the seed (20 homeowners, 25 leads, 12 contractors), lead codes generated (`LEAD-2026-00001`...).

**Next:** run the test suite, add screenshots, start Phase 3 (API).

---

## 2026-12-07 → 12-16 · Phase 1: planning and setup

- Defined the business model and requirements for the homeowner portal, contractor portal and CRM.
- Installed and verified: Git 2.52.0, Node.js 26.13.0, npm 11.20.0, VS Code, SSMS 22.
- Found that the installed engine is SQL Server 2025 Express (not 2022) and documented it (D-003).
- Created the GitHub repository; decided on a public repo with synthetic data (D-002).
