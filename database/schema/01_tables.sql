/* =====================================================================
   Home Services Lead Management Platform
   File    : database/schema/01_tables.sql
   Purpose : Create all tables, keys and constraints.
   Notes   : - All personal data in this project is SYNTHETIC.
             - Times are stored in UTC (DATETIME2 + SYSUTCDATETIME()).
             - Business rules that a single row can enforce live here as
               CHECK / UNIQUE constraints. Rules that need several rows
               live in the stored procedures (04_stored_procedures.sql).
   ===================================================================== */

USE Home_leads;
GO

-- Required for filtered and computed-column indexes.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ---------------------------------------------------------------------
   1. REFERENCE TABLES (lookups)
   --------------------------------------------------------------------- */

-- U.S. states where the platform operates.
CREATE TABLE dbo.States
(
    StateID     INT IDENTITY(1,1) NOT NULL,
    StateCode   CHAR(2)           NOT NULL,
    StateName   NVARCHAR(50)      NOT NULL,
    IsActive    BIT               NOT NULL CONSTRAINT DF_States_IsActive DEFAULT (1),

    CONSTRAINT PK_States           PRIMARY KEY (StateID),
    CONSTRAINT UQ_States_StateCode UNIQUE (StateCode),
    CONSTRAINT UQ_States_StateName UNIQUE (StateName),
    CONSTRAINT CK_States_StateCode CHECK (StateCode LIKE '[A-Z][A-Z]')
);
GO

-- Cities belong to one state. The same city name can exist in two states.
CREATE TABLE dbo.Cities
(
    CityID      INT IDENTITY(1,1) NOT NULL,
    StateID     INT               NOT NULL,
    CityName    NVARCHAR(80)      NOT NULL,

    CONSTRAINT PK_Cities            PRIMARY KEY (CityID),
    CONSTRAINT FK_Cities_States     FOREIGN KEY (StateID) REFERENCES dbo.States (StateID),
    CONSTRAINT UQ_Cities_State_Name UNIQUE (StateID, CityName)
);
GO

-- Home service categories (roofing, plumbing, ...).
CREATE TABLE dbo.Services
(
    ServiceID         INT IDENTITY(1,1) NOT NULL,
    ServiceName       NVARCHAR(50)      NOT NULL,
    Description       NVARCHAR(250)     NULL,
    DefaultLeadPrice  DECIMAL(10,2)     NOT NULL,   -- pay-per-lead price (development assumption)
    IsActive          BIT               NOT NULL CONSTRAINT DF_Services_IsActive DEFAULT (1),

    CONSTRAINT PK_Services             PRIMARY KEY (ServiceID),
    CONSTRAINT UQ_Services_ServiceName UNIQUE (ServiceName),
    CONSTRAINT CK_Services_Price       CHECK (DefaultLeadPrice >= 0)
);
GO

-- Monthly plans offered to contractors.
CREATE TABLE dbo.SubscriptionPlans
(
    PlanID                 INT IDENTITY(1,1) NOT NULL,
    PlanName               NVARCHAR(30)      NOT NULL,
    MonthlyPrice           DECIMAL(10,2)     NOT NULL,
    LeadsPerMonth          SMALLINT          NOT NULL,
    IncludesExclusiveLeads BIT               NOT NULL CONSTRAINT DF_Plans_Exclusive DEFAULT (0),
    IsActive               BIT               NOT NULL CONSTRAINT DF_Plans_IsActive  DEFAULT (1),

    CONSTRAINT PK_SubscriptionPlans PRIMARY KEY (PlanID),
    CONSTRAINT UQ_Plans_PlanName    UNIQUE (PlanName),
    CONSTRAINT CK_Plans_Price       CHECK (MonthlyPrice >= 0),
    CONSTRAINT CK_Plans_Leads       CHECK (LeadsPerMonth > 0)
);
GO

/* ---------------------------------------------------------------------
   2. INTERNAL TEAM
   --------------------------------------------------------------------- */

-- Everyone who logs in to the internal CRM.
CREATE TABLE dbo.Users
(
    UserID        INT IDENTITY(1,1) NOT NULL,
    FirstName     NVARCHAR(50)      NOT NULL,
    LastName      NVARCHAR(50)      NOT NULL,
    Email         NVARCHAR(254)     NOT NULL,
    Role          VARCHAR(20)       NOT NULL,
    PasswordHash  NVARCHAR(255)     NULL,   -- filled in Phase 5 (bcrypt). NEVER plain text.
    IsActive      BIT               NOT NULL CONSTRAINT DF_Users_IsActive  DEFAULT (1),
    CreatedAt     DATETIME2(0)      NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Users       PRIMARY KEY (UserID),
    CONSTRAINT UQ_Users_Email UNIQUE (Email),
    CONSTRAINT CK_Users_Role  CHECK (Role IN ('Admin', 'LeadAgent', 'SalesAgent')),
    CONSTRAINT CK_Users_Email CHECK (Email LIKE '%_@_%._%')
);
GO

-- Agents are users who work leads (LeadAgent) or sell to contractors (SalesAgent).
CREATE TABLE dbo.Agents
(
    AgentID         INT IDENTITY(1,1) NOT NULL,
    UserID          INT               NOT NULL,
    HomeStateID     INT               NULL,      -- state the agent focuses on (optional)
    MaxActiveLeads  SMALLINT          NOT NULL CONSTRAINT DF_Agents_MaxActive DEFAULT (25),
    IsAvailable     BIT               NOT NULL CONSTRAINT DF_Agents_Available DEFAULT (1),

    CONSTRAINT PK_Agents           PRIMARY KEY (AgentID),
    CONSTRAINT UQ_Agents_UserID    UNIQUE (UserID),             -- one agent profile per user
    CONSTRAINT FK_Agents_Users     FOREIGN KEY (UserID)      REFERENCES dbo.Users (UserID),
    CONSTRAINT FK_Agents_States    FOREIGN KEY (HomeStateID) REFERENCES dbo.States (StateID),
    CONSTRAINT CK_Agents_MaxActive CHECK (MaxActiveLeads > 0)
);
GO

/* ---------------------------------------------------------------------
   3. HOMEOWNERS AND LEADS (demand side)
   --------------------------------------------------------------------- */

-- The PERSON. One homeowner can submit many requests (leads) over time.
CREATE TABLE dbo.Homeowners
(
    HomeownerID           INT IDENTITY(1,1) NOT NULL,
    FirstName             NVARCHAR(50)      NOT NULL,
    LastName              NVARCHAR(50)      NOT NULL,
    Email                 NVARCHAR(254)     NULL,
    Phone                 VARCHAR(20)       NOT NULL,
    CityID                INT               NOT NULL,
    ZipCode               CHAR(5)           NOT NULL,
    PreferredContactTime  VARCHAR(10)       NOT NULL CONSTRAINT DF_Homeowners_ContactTime DEFAULT ('Anytime'),
    DoNotContact          BIT               NOT NULL CONSTRAINT DF_Homeowners_DNC        DEFAULT (0),
    IsSynthetic           BIT               NOT NULL CONSTRAINT DF_Homeowners_Synthetic  DEFAULT (1),
    CreatedAt             DATETIME2(0)      NOT NULL CONSTRAINT DF_Homeowners_CreatedAt  DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Homeowners             PRIMARY KEY (HomeownerID),
    CONSTRAINT FK_Homeowners_Cities      FOREIGN KEY (CityID) REFERENCES dbo.Cities (CityID),
    CONSTRAINT CK_Homeowners_Zip         CHECK (ZipCode LIKE '[0-9][0-9][0-9][0-9][0-9]'),
    CONSTRAINT CK_Homeowners_Email       CHECK (Email IS NULL OR Email LIKE '%_@_%._%'),
    CONSTRAINT CK_Homeowners_ContactTime CHECK (PreferredContactTime IN ('Morning', 'Afternoon', 'Evening', 'Anytime'))
);
GO

-- The REQUEST. A lead is one service request from one homeowner.
CREATE TABLE dbo.Leads
(
    LeadID           INT IDENTITY(1,1) NOT NULL,
    HomeownerID      INT               NOT NULL,
    ServiceID        INT               NOT NULL,
    CityID           INT               NOT NULL,   -- where the job is
    ZipCode          CHAR(5)           NOT NULL,
    Description      NVARCHAR(1000)    NOT NULL,
    Urgency          VARCHAR(10)       NOT NULL CONSTRAINT DF_Leads_Urgency DEFAULT ('Normal'),
    Source           VARCHAR(20)       NOT NULL CONSTRAINT DF_Leads_Source  DEFAULT ('Website'),
    Status           VARCHAR(20)       NOT NULL CONSTRAINT DF_Leads_Status  DEFAULT ('New'),
    AssignedAgentID  INT               NULL,

    -- Consent evidence: we never store a lead without documented consent.
    ConsentGiven     BIT               NOT NULL,
    ConsentVersion   VARCHAR(20)       NOT NULL,   -- version of the consent text shown on the form
    ConsentAt        DATETIME2(0)      NOT NULL,

    IsSynthetic      BIT               NOT NULL CONSTRAINT DF_Leads_Synthetic DEFAULT (1),
    CreatedAt        DATETIME2(0)      NOT NULL CONSTRAINT DF_Leads_CreatedAt DEFAULT (SYSUTCDATETIME()),
    UpdatedAt        DATETIME2(0)      NULL,

    -- Human-friendly code, e.g. LEAD-2026-00001 (calculated, never typed by hand).
    LeadCode AS ('LEAD-' + CONVERT(CHAR(4), YEAR(CreatedAt)) + '-'
                 + RIGHT('00000' + CONVERT(VARCHAR(10), LeadID), 5)) PERSISTED,

    CONSTRAINT PK_Leads            PRIMARY KEY (LeadID),
    CONSTRAINT FK_Leads_Homeowners FOREIGN KEY (HomeownerID)     REFERENCES dbo.Homeowners (HomeownerID),
    CONSTRAINT FK_Leads_Services   FOREIGN KEY (ServiceID)       REFERENCES dbo.Services (ServiceID),
    CONSTRAINT FK_Leads_Cities     FOREIGN KEY (CityID)          REFERENCES dbo.Cities (CityID),
    CONSTRAINT FK_Leads_Agents     FOREIGN KEY (AssignedAgentID) REFERENCES dbo.Agents (AgentID),
    CONSTRAINT CK_Leads_Zip        CHECK (ZipCode LIKE '[0-9][0-9][0-9][0-9][0-9]'),
    CONSTRAINT CK_Leads_Urgency    CHECK (Urgency IN ('Low', 'Normal', 'High', 'Emergency')),
    CONSTRAINT CK_Leads_Source     CHECK (Source  IN ('Website', 'Phone', 'GoogleAds', 'Facebook', 'Referral')),
    CONSTRAINT CK_Leads_Status     CHECK (Status  IN ('New', 'Contacting', 'Qualified', 'Unqualified',
                                                      'Assigned', 'Closed', 'DoNotContact')),
    CONSTRAINT CK_Leads_Consent    CHECK (ConsentGiven = 1)
);
GO

-- Every call, email, note or status change on a lead (audit trail).
CREATE TABLE dbo.LeadActivities
(
    ActivityID    INT IDENTITY(1,1) NOT NULL,
    LeadID        INT               NOT NULL,
    AgentID       INT               NULL,      -- NULL = done by the system
    ActivityType  VARCHAR(20)       NOT NULL,
    Outcome       VARCHAR(20)       NULL,
    Notes         NVARCHAR(1000)    NULL,
    FollowUpAt    DATETIME2(0)      NULL,
    CreatedAt     DATETIME2(0)      NOT NULL CONSTRAINT DF_LeadActivities_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_LeadActivities        PRIMARY KEY (ActivityID),
    CONSTRAINT FK_LeadActivities_Leads  FOREIGN KEY (LeadID)  REFERENCES dbo.Leads (LeadID),
    CONSTRAINT FK_LeadActivities_Agents FOREIGN KEY (AgentID) REFERENCES dbo.Agents (AgentID),
    CONSTRAINT CK_LeadActivities_Type   CHECK (ActivityType IN ('Call', 'Email', 'SMS', 'Note', 'StatusChange')),
    CONSTRAINT CK_LeadActivities_Outcome CHECK (Outcome IS NULL OR Outcome IN
        ('Answered', 'NoAnswer', 'Voicemail', 'WrongNumber', 'Qualified', 'NotInterested', 'OptOut'))
);
GO

/* ---------------------------------------------------------------------
   4. CONTRACTORS (supply side / customers who buy leads)
   --------------------------------------------------------------------- */

-- A contractor stays in this table from first cold call to paying customer.
-- PipelineStatus tracks where they are in the sales process.
CREATE TABLE dbo.Contractors
(
    ContractorID      INT IDENTITY(1,1) NOT NULL,
    BusinessName      NVARCHAR(120)     NOT NULL,
    ContactFirstName  NVARCHAR(50)      NOT NULL,
    ContactLastName   NVARCHAR(50)      NOT NULL,
    Email             NVARCHAR(254)     NULL,
    Phone             VARCHAR(20)       NOT NULL,
    CityID            INT               NOT NULL,   -- business headquarters
    LicenseNumber     NVARCHAR(50)      NULL,
    IsVerified        BIT               NOT NULL CONSTRAINT DF_Contractors_Verified  DEFAULT (0),
    PipelineStatus    VARCHAR(20)       NOT NULL CONSTRAINT DF_Contractors_Pipeline  DEFAULT ('NewProspect'),
    SalesAgentID      INT               NULL,
    ContactAttempts   SMALLINT          NOT NULL CONSTRAINT DF_Contractors_Attempts  DEFAULT (0),
    LastContactAt     DATETIME2(0)      NULL,
    NextFollowUpAt    DATETIME2(0)      NULL,
    IsSynthetic       BIT               NOT NULL CONSTRAINT DF_Contractors_Synthetic DEFAULT (1),
    CreatedAt         DATETIME2(0)      NOT NULL CONSTRAINT DF_Contractors_CreatedAt DEFAULT (SYSUTCDATETIME()),
    UpdatedAt         DATETIME2(0)      NULL,

    CONSTRAINT PK_Contractors              PRIMARY KEY (ContractorID),
    CONSTRAINT UQ_Contractors_BusinessName UNIQUE (BusinessName),
    CONSTRAINT FK_Contractors_Cities       FOREIGN KEY (CityID)       REFERENCES dbo.Cities (CityID),
    CONSTRAINT FK_Contractors_Agents       FOREIGN KEY (SalesAgentID) REFERENCES dbo.Agents (AgentID),
    CONSTRAINT CK_Contractors_Email        CHECK (Email IS NULL OR Email LIKE '%_@_%._%'),
    CONSTRAINT CK_Contractors_Attempts     CHECK (ContactAttempts >= 0),
    CONSTRAINT CK_Contractors_Pipeline     CHECK (PipelineStatus IN
        ('NewProspect', 'ContactAttempted', 'VoicemailLeft', 'Contacted', 'Pitched',
         'Trial', 'Negotiation', 'ClosedWon', 'ClosedLost', 'FollowUp'))
);
GO

-- Which services each contractor offers (many-to-many).
CREATE TABLE dbo.ContractorServices
(
    ContractorID  INT NOT NULL,
    ServiceID     INT NOT NULL,

    CONSTRAINT PK_ContractorServices             PRIMARY KEY (ContractorID, ServiceID),
    CONSTRAINT FK_ContractorServices_Contractors FOREIGN KEY (ContractorID)
        REFERENCES dbo.Contractors (ContractorID) ON DELETE CASCADE,
    CONSTRAINT FK_ContractorServices_Services    FOREIGN KEY (ServiceID)
        REFERENCES dbo.Services (ServiceID)
);
GO

-- Which cities each contractor covers (many-to-many).
CREATE TABLE dbo.ContractorServiceAreas
(
    ContractorID  INT NOT NULL,
    CityID        INT NOT NULL,

    CONSTRAINT PK_ContractorServiceAreas             PRIMARY KEY (ContractorID, CityID),
    CONSTRAINT FK_ContractorServiceAreas_Contractors FOREIGN KEY (ContractorID)
        REFERENCES dbo.Contractors (ContractorID) ON DELETE CASCADE,
    CONSTRAINT FK_ContractorServiceAreas_Cities      FOREIGN KEY (CityID)
        REFERENCES dbo.Cities (CityID)
);
GO

-- Sales activity with contractors (calls, pitches, follow-ups).
CREATE TABLE dbo.ContractorActivities
(
    ActivityID    INT IDENTITY(1,1) NOT NULL,
    ContractorID  INT               NOT NULL,
    AgentID       INT               NULL,
    ActivityType  VARCHAR(20)       NOT NULL,
    Outcome       VARCHAR(20)       NULL,
    Notes         NVARCHAR(1000)    NULL,
    FollowUpAt    DATETIME2(0)      NULL,
    CreatedAt     DATETIME2(0)      NOT NULL CONSTRAINT DF_ContractorActivities_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_ContractorActivities             PRIMARY KEY (ActivityID),
    CONSTRAINT FK_ContractorActivities_Contractors FOREIGN KEY (ContractorID) REFERENCES dbo.Contractors (ContractorID),
    CONSTRAINT FK_ContractorActivities_Agents      FOREIGN KEY (AgentID)      REFERENCES dbo.Agents (AgentID),
    CONSTRAINT CK_ContractorActivities_Type        CHECK (ActivityType IN ('Call', 'Email', 'SMS', 'Meeting', 'Note', 'StatusChange')),
    CONSTRAINT CK_ContractorActivities_Outcome     CHECK (Outcome IS NULL OR Outcome IN
        ('Answered', 'NoAnswer', 'Voicemail', 'Interested', 'NotInterested', 'CallbackRequested', 'Signed'))
);
GO

/* ---------------------------------------------------------------------
   5. SUBSCRIPTIONS AND LEAD DISTRIBUTION
   --------------------------------------------------------------------- */

-- Subscription history. A contractor keeps old (cancelled) rows as history.
CREATE TABLE dbo.ContractorSubscriptions
(
    SubscriptionID  INT IDENTITY(1,1) NOT NULL,
    ContractorID    INT               NOT NULL,
    PlanID          INT               NOT NULL,
    Status          VARCHAR(15)       NOT NULL,
    StartDate       DATE              NOT NULL,
    RenewalDate     DATE              NOT NULL,   -- next billing date
    CancelledAt     DATE              NULL,
    CreatedAt       DATETIME2(0)      NOT NULL CONSTRAINT DF_Subscriptions_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_ContractorSubscriptions PRIMARY KEY (SubscriptionID),
    CONSTRAINT FK_Subscriptions_Contractors FOREIGN KEY (ContractorID) REFERENCES dbo.Contractors (ContractorID),
    CONSTRAINT FK_Subscriptions_Plans       FOREIGN KEY (PlanID)       REFERENCES dbo.SubscriptionPlans (PlanID),
    CONSTRAINT CK_Subscriptions_Status      CHECK (Status IN ('Trial', 'Active', 'PastDue', 'Cancelled')),
    CONSTRAINT CK_Subscriptions_Dates       CHECK (RenewalDate > StartDate),
    CONSTRAINT CK_Subscriptions_Cancelled   CHECK ((Status = 'Cancelled' AND CancelledAt IS NOT NULL)
                                                OR (Status <> 'Cancelled' AND CancelledAt IS NULL))
);
GO

-- Which contractor received which lead, at what price, and what happened.
CREATE TABLE dbo.LeadAssignments
(
    AssignmentID    INT IDENTITY(1,1) NOT NULL,
    LeadID          INT               NOT NULL,
    ContractorID    INT               NOT NULL,
    SubscriptionID  INT               NULL,       -- NULL = pay-per-lead purchase
    IsExclusive     BIT               NOT NULL CONSTRAINT DF_Assignments_Exclusive DEFAULT (0),
    Price           DECIMAL(10,2)     NOT NULL,   -- 0.00 when covered by a subscription
    Status          VARCHAR(15)       NOT NULL CONSTRAINT DF_Assignments_Status    DEFAULT ('Sent'),
    AssignedAt      DATETIME2(0)      NOT NULL CONSTRAINT DF_Assignments_AssignedAt DEFAULT (SYSUTCDATETIME()),
    RespondedAt     DATETIME2(0)      NULL,

    CONSTRAINT PK_LeadAssignments             PRIMARY KEY (AssignmentID),
    CONSTRAINT FK_Assignments_Leads           FOREIGN KEY (LeadID)         REFERENCES dbo.Leads (LeadID),
    CONSTRAINT FK_Assignments_Contractors     FOREIGN KEY (ContractorID)   REFERENCES dbo.Contractors (ContractorID),
    CONSTRAINT FK_Assignments_Subscriptions   FOREIGN KEY (SubscriptionID) REFERENCES dbo.ContractorSubscriptions (SubscriptionID),
    CONSTRAINT UQ_Assignments_Lead_Contractor UNIQUE (LeadID, ContractorID),   -- same lead never sold twice to same contractor
    CONSTRAINT CK_Assignments_Price           CHECK (Price >= 0),
    CONSTRAINT CK_Assignments_Status          CHECK (Status IN ('Sent', 'Accepted', 'Rejected', 'Refunded'))
);
GO

PRINT '13 tables created.';
GO
