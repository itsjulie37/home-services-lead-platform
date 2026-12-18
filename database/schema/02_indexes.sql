/* =====================================================================
   Home Services Lead Management Platform
   File    : database/schema/02_indexes.sql
   Purpose : Indexes for the most common queries of the CRM and API.
   Why     : SQL Server indexes PRIMARY KEY and UNIQUE columns
             automatically, but NOT foreign keys. These indexes support
             joins and the filters agents use every day
             (status, date, state/city, service).
   ===================================================================== */

USE Home_leads;
GO

-- Required for filtered and computed-column indexes.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Homeowners: unique email when present (lets us reuse a returning homeowner).
CREATE UNIQUE INDEX UX_Homeowners_Email
    ON dbo.Homeowners (Email)
    WHERE Email IS NOT NULL;

CREATE INDEX IX_Homeowners_Phone  ON dbo.Homeowners (Phone);
CREATE INDEX IX_Homeowners_CityID ON dbo.Homeowners (CityID);

-- Leads: lookup by code, agent work queue, matching by service + city.
CREATE UNIQUE INDEX UX_Leads_LeadCode ON dbo.Leads (LeadCode);
CREATE INDEX IX_Leads_Status_CreatedAt  ON dbo.Leads (Status, CreatedAt DESC);
CREATE INDEX IX_Leads_HomeownerID       ON dbo.Leads (HomeownerID);
CREATE INDEX IX_Leads_AssignedAgentID   ON dbo.Leads (AssignedAgentID) INCLUDE (Status);
CREATE INDEX IX_Leads_Service_City      ON dbo.Leads (ServiceID, CityID);

CREATE INDEX IX_LeadActivities_LeadID   ON dbo.LeadActivities (LeadID, CreatedAt DESC);

-- Contractors: sales pipeline views.
CREATE INDEX IX_Contractors_PipelineStatus ON dbo.Contractors (PipelineStatus) INCLUDE (NextFollowUpAt);
CREATE INDEX IX_Contractors_SalesAgentID   ON dbo.Contractors (SalesAgentID);
CREATE INDEX IX_ContractorActivities_ContractorID ON dbo.ContractorActivities (ContractorID, CreatedAt DESC);

-- Reverse lookups for matching: "who serves Roofing?" / "who covers Dallas?"
CREATE INDEX IX_ContractorServices_ServiceID  ON dbo.ContractorServices (ServiceID);
CREATE INDEX IX_ContractorServiceAreas_CityID ON dbo.ContractorServiceAreas (CityID);

-- Business rule: a contractor can have only ONE open subscription at a time.
-- (Cancelled rows are history and are excluded from the rule.)
CREATE UNIQUE INDEX UX_Subscriptions_OneOpenPerContractor
    ON dbo.ContractorSubscriptions (ContractorID)
    WHERE Status IN ('Trial', 'Active', 'PastDue');

-- Monthly usage per contractor (used to enforce plan limits).
CREATE INDEX IX_Assignments_Contractor_AssignedAt
    ON dbo.LeadAssignments (ContractorID, AssignedAt) INCLUDE (Status, SubscriptionID);
GO

PRINT 'Indexes created.';
GO
