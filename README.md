# Home Services Lead Management Platform

> A full-stack platform that captures homeowner repair requests, qualifies them through an internal CRM, and distributes them to subscribed contractors, with consent tracking, opt-out rules and plan limits enforced in the database.

![Status](https://img.shields.io/badge/status-in%20active%20development-orange)
![Phase](https://img.shields.io/badge/current%20phase-2%20%E2%80%94%20database-blue)
![Database](https://img.shields.io/badge/SQL%20Server-2025%20Express-CC2927)
![Data](https://img.shields.io/badge/data-100%25%20synthetic-brightgreen)

**Public engineering lab.** Every person, business, phone number and email in this repository is **fictional** (see [Data Policy](docs/DATA_POLICY.md)). No real customer data is ever committed.

---

## The problem

Homeowners need trustworthy contractors fast; small contractors spend hours prospecting for jobs. A lead-generation company sits in the middle:

```
Homeowner submits request  →  Agent verifies & qualifies  →  Lead is distributed to 1–3 contractors
      (website / phone)            (internal CRM)              (subscription or pay-per-lead)
```

Doing this correctly is harder than a contact form. The platform has to:

- keep **evidence of consent** for every request and honor **Do Not Contact** opt-outs everywhere;
- route each lead to the **right agent** (state, workload) and the **right contractors** (service + city coverage);
- respect **exclusive vs. shared** leads (max 3 contractors per shared lead);
- enforce **monthly plan limits** and distribute leads **fairly** (least-served contractor first);
- track a **contractor sales pipeline** from cold call to paying customer;
- be safe under concurrency: two agents must not sell the same lead twice.

## Architecture

```
┌──────────────────────┐   ┌──────────────────────┐   ┌──────────────────────┐
│  Homeowner portal    │   │  Contractor portal   │   │  Internal CRM        │
│  React + Vite        │   │  React + Vite        │   │  (agents, admin)     │
└──────────┬───────────┘   └──────────┬───────────┘   └──────────┬───────────┘
           └───────────────┬──────────┴──────────────────────────┘
                           ▼
                ┌──────────────────────┐
                │  REST API            │   Node.js + Express, validation,
                │  (Phase 3)           │   JWT auth + roles (Phase 5)
                └──────────┬───────────┘
                           ▼  mssql driver, calls stored procedures
                ┌──────────────────────┐
                │  SQL Server          │   13 tables · 4 views · 4 procedures
                │  Home_leads          │   constraints + transactional rules
                └──────────────────────┘
```

Business rules that must never be broken live **in the database** (constraints + transactional stored procedures), so every client (API, admin scripts, future apps) is protected the same way.

## Tech stack

| Layer | Technology | Status |
|---|---|---|
| Database | Microsoft SQL Server 2025 Express, T-SQL, SSMS 22 | ✅ Built |
| Backend | Node.js 26 LTS, Express, `mssql` driver | 🔜 Phase 3 |
| Frontend | React + Vite | 🔜 Phase 4 |
| Auth | JWT + bcrypt, role-based access (Admin / LeadAgent / SalesAgent) | 🔜 Phase 5 |
| Testing | T-SQL test suite (now), Jest + Supertest (Phase 6) | 🟡 In progress |
| Tooling | Git, GitHub, VS Code, Postman | ✅ |

## What is built so far (Phase 2: Database)

| Area | Highlights |
|---|---|
| **Schema** | 13 normalized tables; homeowner (person) separated from lead (request); contractors stay in one table across the whole sales pipeline; many-to-many services and service areas |
| **Integrity** | Primary/foreign keys, `CHECK` constraints for every status list, ZIP and email formats, consent required, filtered unique index allowing only **one open subscription per contractor** |
| **Logic** | `usp_CreateLead` (find-or-create homeowner, auto-assign least busy agent), `usp_UpdateLeadStatus` (opt-out cascade), `usp_AssignLeadToContractor` (eligibility, exclusivity, plan limits, fairness, row locking), `usp_LogContractorActivity` |
| **Reporting** | Views for lead details, contractor pipeline, subscription usage and revenue; 10 business queries |
| **Data** | 20 homeowners, 25 leads, 12 contractors, 8 subscriptions, activity history, all synthetic |
| **Tests** | 23 automated checks (constraints, happy paths, and every business-rule error), self-cleaning |

Full details: **[docs/DATABASE.md](docs/DATABASE.md)**

## Run it locally

**Requirements:** Windows, SQL Server 2019+ (Express is fine), SSMS 22.

1. Clone the repository:
   ```powershell
   git clone https://github.com/itsjulie37/home-services-lead-platform.git
   ```
2. Open `database/run_all.sql` in SSMS.
3. Enable **Query → SQLCMD Mode**, and set `RepoPath` to your clone folder.
4. Press **F5**. The database `Home_leads` is created and filled with demo data.
5. Open `database/tests/verify_database.sql` and press **F5**. The last grid should show **0 failed**.

Step-by-step setup: [docs/SETUP.md](docs/SETUP.md)

## Repository structure

```
home-services-lead-platform/
├── database/
│   ├── run_all.sql                # one-click rebuild (SQLCMD mode)
│   ├── 00_create_database.sql
│   ├── schema/                    # tables, indexes, views, stored procedures
│   ├── seeds/                     # reference data + synthetic demo data
│   ├── tests/                     # automated database tests
│   └── queries/                   # business questions answered in SQL
├── docs/                          # roadmap, database design, decisions, dev log
├── backend/                       # Phase 3
├── frontend/                      # Phase 4
├── SECURITY.md
└── README.md
```

## Roadmap

| Phase | Deliverable | Target | Status |
|---|---|---|---|
| 1 | Planning, business requirements, environment, repository | Dec 7 – 16, 2026 | ✅ Done |
| 2 | Database design, SQL implementation, synthetic data, tests | Dec 17 – 22 | 🟡 In progress |
| 3 | REST API (Express + mssql), validation, Postman collection | Dec 23 – Jan 3 | ⬜ |
| 4 | Homeowner + contractor web portals (React) | Jan 4 – 10, 2027 | ⬜ |
| 5 | Internal CRM dashboard, authentication, roles | Jan 11 – 16 | ⬜ |
| 6 | Automated API tests, CI with GitHub Actions | Jan 17 – 19 | ⬜ |
| 7 | Demo deployment, screenshots, final documentation | Jan 20 – 21 | ⬜ |

Details: [docs/ROADMAP.md](docs/ROADMAP.md) · Daily progress: [docs/DEVLOG.md](docs/DEVLOG.md) · Why things are built this way: [docs/DECISIONS.md](docs/DECISIONS.md)

## How this project is developed

This project is built with an **AI coding assistant as a pair programmer**. I define the business rules and architecture, review every generated change, run and test it locally, and record the reasoning behind decisions in [docs/DECISIONS.md](docs/DECISIONS.md). The development log shows what was built each day and what problems came up.

## Author

**Juliana (Julie) Polanco**, Computer Systems student at UTESA (Santiago, Dominican Republic), with 8+ years in U.S. customer-experience, sales and recruiting operations, which is the domain knowledge behind this platform.

---

<sub>All data in this repository is synthetic. Phone numbers use the 555-01xx range reserved for fiction; emails use the reserved `example.com` domain.</sub>
