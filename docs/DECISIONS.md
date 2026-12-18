# Technical Decision Log

Short records of important decisions: the context, the choice, and the trade-off.

---

### D-001 · One relational database for all states (2026-12-07)
**Context:** The business will operate in several U.S. states.
**Decision:** One database with `States` and `Cities` reference tables; data is filtered by state/city.
**Alternatives:** One database per state. Rejected: duplicated schema, harder reporting, harder to move agents and contractors between states.

### D-002 · Synthetic data from day one; public repository (2026-12-09)
**Context:** The project is both a portfolio piece and the base of a real business.
**Decision:** This repository is public and only contains synthetic data. The real business will be a separate private project.
**Trade-off:** Some business-specific details (real pricing, brand) are intentionally left out.

### D-003 · SQL Server 2025 Express (2026-12-15)
**Context:** The plan said SQL Server 2022; the installed engine is SQL Server 2025 Express (17.0.1000.7).
**Decision:** Use the installed 2025 engine. Scripts avoid 2025-only features so they also run on SQL Server 2019/2022.

### D-004 · Separate the person (Homeowner) from the request (Lead) (2026-12-17)
**Context:** One homeowner can request several services over time.
**Decision:** `Homeowners` 1 → N `Leads`. Returning homeowners are matched by email, then phone.
**Benefit:** No duplicated people; opt-outs apply to the person, not only to one request.

### D-005 · Contractors stay in one table through the whole sales pipeline (2026-12-17)
**Context:** Initial idea was separate lists for "prospects" and "paying contractors".
**Decision:** One `Contractors` table with `PipelineStatus`; subscriptions in `ContractorSubscriptions` (with history).
**Benefit:** No copying rows between tables; full history from first call to cancellation.

### D-006 · Critical business rules live in the database (2026-12-17)
**Context:** Rules like consent, opt-out, exclusivity and plan limits must hold no matter which client writes data.
**Decision:** Constraints + stored procedures with transactions and row locks; the API will call procedures instead of raw INSERT/UPDATE.
**Trade-off:** More T-SQL to maintain; logic is less visible from the JavaScript code. Mitigated with documentation and custom error numbers.

### D-007 · Fair distribution with plan limits (2026-12-17)
**Decision:** Automatic distribution picks the subscribed contractor with the fewest leads this month that still has capacity. Pay-per-lead sales are manual.
**Known limitation:** Uses the calendar month, not each contractor's billing cycle.

### D-008 · Stack for the application layers (2026-12-07)
**Decision:** React + Vite (frontend), Node.js + Express (API), `mssql` driver.
**Reason:** One language (JavaScript) across frontend and backend; mature SQL Server driver.
