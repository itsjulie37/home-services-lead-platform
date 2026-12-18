# Development Roadmap

**Start:** December 7, 2026 · **Target MVP delivery:** January 21, 2027 (≈ 6.5 weeks)

Each phase ends with working code, tests and a documentation update pushed to GitHub. Phases are done **in order**: each one builds on the previous one.

---

## ✅ Phase 1: Planning & environment (Dec 7 – 16)

- [x] Business model: homeowners → lead qualification → contractor distribution
- [x] Requirements: two public portals + internal CRM + lead distribution
- [x] Decision: public repository with **synthetic data only**; real business will live in a separate private project
- [x] Tools installed and verified: Git, Node.js + npm, VS Code, SQL Server 2025 Express, SSMS 22
- [x] GitHub repository created

## 🟡 Phase 2: Database (Dec 17 – 22)

- [x] Relational model (13 tables) and ER diagram
- [x] Constraints for statuses, formats, consent and subscription rules
- [x] Indexes for CRM queries
- [x] Views for dashboards
- [x] Stored procedures for lead creation, status changes, distribution, contractor sales activity
- [x] Synthetic seed data
- [x] Automated database tests
- [x] Run everything on the local SQL Server and confirm 23/23 tests pass
- [ ] Screenshot of the database diagram and test results added to `docs/images/`

## ⬜ Phase 3: Backend API (Dec 23 – Jan 3)

- [ ] Enable TCP/IP on SQL Server and create a least-privilege SQL login for the API
- [ ] `backend/` project: Express, `mssql`, `dotenv`, folder structure (routes / controllers / services)
- [ ] Endpoints: `POST /api/leads`, `GET /api/leads`, `GET /api/leads/:id`, `PATCH /api/leads/:id/status`, `POST /api/leads/:id/assignments`, `GET /api/contractors`, `POST /api/contractors/:id/activities`, `GET /api/reports/*`
- [ ] Input validation and mapping of SQL errors 50001–50030 to HTTP responses
- [ ] Postman collection in `docs/postman/`

## ⬜ Phase 4: Public web portals (Jan 4 – 10)

- [ ] React + Vite project
- [ ] Homeowner site: home, services, how it works, request form (with consent checkbox), privacy page placeholder
- [ ] Contractor site: benefits, plans, "become a partner" form
- [ ] Forms connected to the API

## ⬜ Phase 5: Internal CRM + authentication (Jan 11 – 16)

- [ ] Login with JWT, passwords hashed with bcrypt
- [ ] Roles: Admin, LeadAgent, SalesAgent
- [ ] Agent work queue, lead detail page with activity history
- [ ] Contractor pipeline board, distribution screen
- [ ] Admin dashboard (funnel, demand map, revenue, plan usage)

## ⬜ Phase 6: Quality (Jan 17 – 19)

- [ ] API tests with Jest + Supertest
- [ ] GitHub Actions: lint + tests on every push
- [ ] Error handling and logging review

## ⬜ Phase 7: Demo & delivery (Jan 20 – 21)

- [ ] Online demo (or recorded walkthrough)
- [ ] Screenshots and GIFs in the README
- [ ] Final architecture and API documentation

---

## Out of scope for the MVP (future, private business version)

Real phone system (Twilio/Dialpad), paid advertising integrations, payment processing and recurring billing, legal documents reviewed by a U.S. attorney, production hosting with backups.
