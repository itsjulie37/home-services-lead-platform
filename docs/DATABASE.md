# Database Design: `Home_leads`

Engine: **Microsoft SQL Server 2025 Express** (scripts are compatible with SQL Server 2019+).
Managed with **SSMS 22**. All scripts live in [`/database`](../database).

## 1. Entity-relationship diagram

```mermaid
erDiagram
    States ||--o{ Cities : contains
    States ||--o{ Agents : "home state of"
    Cities ||--o{ Homeowners : "lives in"
    Cities ||--o{ Leads : "job located in"
    Cities ||--o{ Contractors : "headquartered in"
    Cities ||--o{ ContractorServiceAreas : "covered by"

    Users ||--o| Agents : "has profile"
    Agents ||--o{ Leads : "works"
    Agents ||--o{ LeadActivities : logs
    Agents ||--o{ Contractors : "sells to"
    Agents ||--o{ ContractorActivities : logs

    Homeowners ||--o{ Leads : submits
    Services ||--o{ Leads : "requested in"
    Leads ||--o{ LeadActivities : has
    Leads ||--o{ LeadAssignments : "distributed as"

    Contractors ||--o{ ContractorServices : offers
    Services ||--o{ ContractorServices : "offered by"
    Contractors ||--o{ ContractorServiceAreas : covers
    Contractors ||--o{ ContractorActivities : has
    Contractors ||--o{ ContractorSubscriptions : subscribes
    SubscriptionPlans ||--o{ ContractorSubscriptions : "plan of"
    Contractors ||--o{ LeadAssignments : receives
    ContractorSubscriptions |o--o{ LeadAssignments : covers

    Leads {
        int LeadID PK
        string LeadCode "LEAD-YYYY-NNNNN (computed)"
        int HomeownerID FK
        int ServiceID FK
        int CityID FK
        string Status
        string Urgency
        string Source
        int AssignedAgentID FK
        bit ConsentGiven "must be 1"
        string ConsentVersion
        datetime ConsentAt
    }
    LeadAssignments {
        int AssignmentID PK
        int LeadID FK
        int ContractorID FK
        int SubscriptionID FK "NULL = pay-per-lead"
        bit IsExclusive
        decimal Price
        string Status
    }
```

## 2. Tables

| Group | Table | Purpose |
|---|---|---|
| Reference | `States`, `Cities` | Supported markets. One database for all states, filtered by state/city, not one database per state |
| Reference | `Services` | Service categories and their default pay-per-lead price |
| Reference | `SubscriptionPlans` | Starter / Growth / Professional plans (monthly price, lead limit, exclusivity) |
| Team | `Users` | Everyone who logs in to the CRM; `Role` = Admin, LeadAgent, SalesAgent |
| Team | `Agents` | Work profile of a user: home state, capacity (`MaxActiveLeads`), availability |
| Demand | `Homeowners` | The **person**. Reused when the same homeowner submits again |
| Demand | `Leads` | The **request**. One homeowner → many leads. Stores consent evidence |
| Demand | `LeadActivities` | Audit trail of calls, emails, notes and status changes on a lead |
| Supply | `Contractors` | A contractor stays here from first cold call to paying customer (`PipelineStatus`) |
| Supply | `ContractorServices` | Many-to-many: which services a contractor offers |
| Supply | `ContractorServiceAreas` | Many-to-many: which cities a contractor covers |
| Supply | `ContractorActivities` | Sales touches with contractors |
| Revenue | `ContractorSubscriptions` | Subscription history (trial, active, past due, cancelled) |
| Revenue | `LeadAssignments` | Which contractor got which lead, price, and outcome |

### Status values

| Entity | Allowed values |
|---|---|
| Lead `Status` | New → Contacting → Qualified / Unqualified → Assigned → Closed; DoNotContact (terminal) |
| Lead `Urgency` | Low, Normal, High, Emergency |
| Lead `Source` | Website, Phone, GoogleAds, Facebook, Referral |
| Contractor `PipelineStatus` | NewProspect, ContactAttempted, VoicemailLeft, Contacted, Pitched, Trial, Negotiation, ClosedWon, ClosedLost, FollowUp |
| Subscription `Status` | Trial, Active, PastDue, Cancelled |
| Assignment `Status` | Sent, Accepted, Rejected, Refunded |

## 3. Business rules and where they are enforced

| # | Rule | Enforced by |
|---|---|---|
| R1 | No lead is stored without documented consent (version + timestamp) | `CK_Leads_Consent`, `usp_CreateLead` (50001) |
| R2 | Leads are accepted only in active states/cities and active services | `usp_CreateLead` (50002, 50003) |
| R3 | A returning homeowner is reused, not duplicated (match by email, else phone) | `UX_Homeowners_Email`, `usp_CreateLead` |
| R4 | New leads are auto-assigned to the least busy available agent, same state first | `usp_CreateLead` |
| R5 | An opt-out marks the homeowner Do Not Contact and closes all their open leads; DNC leads can't change or be sold | `usp_UpdateLeadStatus` (50011), `usp_AssignLeadToContractor` (50021), `usp_CreateLead` (50004) |
| R6 | Only Qualified leads are distributed | `usp_AssignLeadToContractor` (50022) |
| R7 | Shared lead: max 3 contractors. Exclusive lead: only 1 | `usp_AssignLeadToContractor` (50023, 50024) |
| R8 | Contractor must offer the service, cover the city and be a customer | `usp_AssignLeadToContractor` (50025, 50026) |
| R9 | Monthly plan limits; least-served contractor first (fairness) | `usp_AssignLeadToContractor`, `vw_SubscriptionUsage` |
| R10 | Same lead never sold twice to the same contractor | `UQ_Assignments_Lead_Contractor` |
| R11 | Max one open subscription per contractor | `UX_Subscriptions_OneOpenPerContractor` (filtered unique index) |
| R12 | Two agents cannot distribute the same lead at the same time | `UPDLOCK, HOLDLOCK` on the lead row inside the transaction |

## 4. Stored procedures

| Procedure | Used by (future API endpoint) | Returns |
|---|---|---|
| `usp_CreateLead` | `POST /api/leads` (homeowner form) | New lead row from `vw_LeadDetails`, `@NewLeadID` |
| `usp_UpdateLeadStatus` | `PATCH /api/leads/:id/status` | — |
| `usp_AssignLeadToContractor` | `POST /api/leads/:id/assignments` | Assignment row, `@AssignmentID` |
| `usp_LogContractorActivity` | `POST /api/contractors/:id/activities` | — |

All procedures use `SET XACT_ABORT ON` + `TRY/CATCH` + explicit transactions, and raise **custom error numbers** (`50001`–`50030`) so the API can translate them into clear HTTP responses (e.g. 50025 → `409 Conflict: no eligible contractor`).

## 5. Views

| View | Purpose |
|---|---|
| `vw_LeadDetails` | Lead + homeowner + service + location + agent + number of contractors assigned |
| `vw_ContractorPipeline` | Sales status, services, coverage and current plan per contractor |
| `vw_SubscriptionUsage` | Leads received this month vs. plan limit |
| `vw_ContractorRevenue` | Subscription fee + pay-per-lead revenue per contractor |

## 6. Indexing strategy

SQL Server indexes primary keys and unique constraints automatically, but **not foreign keys**. `02_indexes.sql` adds indexes for the joins and filters the CRM uses daily: lead queue by status/date, agent workload, matching by service + city, follow-up lists, and monthly usage per contractor.

## 7. Testing

`database/tests/verify_database.sql` runs **23 checks**:

- **A** Seed sanity: counts, synthetic flags, reserved emails/phones, lead code format
- **B** Constraints: invalid ZIP rejected, second open subscription rejected
- **C** `usp_CreateLead`: consent, area, service, opted-out homeowner, happy path, returning homeowner
- **D** `usp_AssignLeadToContractor`: auto-assign, pay-per-lead pricing, no eligible contractor, exclusivity, DNC, unqualified lead, wrong service area, max 3 contractors
- **E** `usp_UpdateLeadStatus`: opt-out cascade, DNC lock, `Assigned` reserved for the distribution procedure

Happy-path tests run inside a transaction that is rolled back, so the demo data never changes.

## 8. Known limitations / next steps

- Plan limits use the **calendar month**; billing-cycle windows (from `RenewalDate`) are a future improvement.
- Phone numbers are stored as text; E.164 normalization will be done in the API layer (Phase 3).
- `PasswordHash` is empty until authentication is implemented (Phase 5).
- Production would add a separate database, least-privilege SQL logins for the API, and automated backups.
