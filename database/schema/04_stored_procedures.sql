/* =====================================================================
   Home Services Lead Management Platform
   File    : database/schema/04_stored_procedures.sql
   Purpose : Business logic that must run as ONE unit (transaction).
             The Node.js API (Phase 3) will call these procedures
             instead of writing raw INSERT/UPDATE statements.

   Custom error numbers (THROW 50xxx) so the API can map them to
   friendly HTTP responses:
     50001-50005  usp_CreateLead
     50010-50013  usp_UpdateLeadStatus
     50020-50026  usp_AssignLeadToContractor
     50030        usp_LogContractorActivity
   ===================================================================== */

USE Home_leads;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =====================================================================
   usp_CreateLead
   Called when a homeowner submits the website form (or an agent enters
   a phone request).
     1. Validates consent, area and service.
     2. Reuses the homeowner if they already exist (email, else phone).
     3. Creates the lead.
     4. Auto-assigns the least busy available lead agent
        (agents focused on the same state go first).
     5. Logs the creation in LeadActivities.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_CreateLead
    @FirstName            NVARCHAR(50),
    @LastName             NVARCHAR(50),
    @Email                NVARCHAR(254) = NULL,
    @Phone                VARCHAR(20),
    @StateCode            CHAR(2),
    @CityName             NVARCHAR(80),
    @ZipCode              CHAR(5),
    @ServiceName          NVARCHAR(50),
    @Description          NVARCHAR(1000),
    @Urgency              VARCHAR(10)   = 'Normal',
    @Source               VARCHAR(20)   = 'Website',
    @PreferredContactTime VARCHAR(10)   = 'Anytime',
    @ConsentGiven         BIT,
    @ConsentVersion       VARCHAR(20),
    @IsSynthetic          BIT           = 1,
    @NewLeadID            INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- any runtime error rolls back the whole transaction

    DECLARE @CityID INT, @StateID INT, @ServiceID INT, @HomeownerID INT, @AgentID INT;

    BEGIN TRY
        -- 1. Validation ------------------------------------------------
        IF ISNULL(@ConsentGiven, 0) = 0
            THROW 50001, 'A lead cannot be created without the homeowner''s consent.', 1;

        SELECT @CityID = c.CityID, @StateID = s.StateID
          FROM dbo.Cities c
          JOIN dbo.States s ON s.StateID = c.StateID
         WHERE s.StateCode = @StateCode
           AND c.CityName  = @CityName
           AND s.IsActive  = 1;

        IF @CityID IS NULL
            THROW 50002, 'City/state is not in a supported service area.', 1;

        SELECT @ServiceID = ServiceID
          FROM dbo.Services
         WHERE ServiceName = @ServiceName AND IsActive = 1;

        IF @ServiceID IS NULL
            THROW 50003, 'Service category not found or inactive.', 1;

        IF LEN(LTRIM(RTRIM(ISNULL(@Description, N'')))) < 10
            THROW 50005, 'Please describe the job (at least 10 characters).', 1;

        BEGIN TRANSACTION;

        -- 2. Find or create the homeowner -------------------------------
        IF @Email IS NOT NULL
            SELECT @HomeownerID = HomeownerID
              FROM dbo.Homeowners WITH (UPDLOCK, HOLDLOCK)
             WHERE Email = @Email;
        ELSE
            SELECT TOP (1) @HomeownerID = HomeownerID
              FROM dbo.Homeowners WITH (UPDLOCK, HOLDLOCK)
             WHERE Phone = @Phone
             ORDER BY HomeownerID;

        IF @HomeownerID IS NULL
        BEGIN
            INSERT INTO dbo.Homeowners
                (FirstName, LastName, Email, Phone, CityID, ZipCode, PreferredContactTime, IsSynthetic)
            VALUES
                (@FirstName, @LastName, @Email, @Phone, @CityID, @ZipCode, @PreferredContactTime, @IsSynthetic);

            SET @HomeownerID = SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF EXISTS (SELECT 1 FROM dbo.Homeowners WHERE HomeownerID = @HomeownerID AND DoNotContact = 1)
                THROW 50004, 'This homeowner previously opted out (Do Not Contact). Review manually.', 1;

            UPDATE dbo.Homeowners
               SET Phone = @Phone,
                   PreferredContactTime = @PreferredContactTime
             WHERE HomeownerID = @HomeownerID;
        END

        -- 3. Pick the least busy available lead agent --------------------
        SELECT TOP (1) @AgentID = a.AgentID
          FROM dbo.Agents a
          JOIN dbo.Users  u ON u.UserID = a.UserID
          OUTER APPLY ( SELECT COUNT(*) AS OpenLeads
                          FROM dbo.Leads l
                         WHERE l.AssignedAgentID = a.AgentID
                           AND l.Status IN ('New', 'Contacting', 'Qualified') ) w
         WHERE u.Role = 'LeadAgent'
           AND u.IsActive = 1
           AND a.IsAvailable = 1
           AND w.OpenLeads < a.MaxActiveLeads
         ORDER BY CASE WHEN a.HomeStateID = @StateID THEN 0 ELSE 1 END,
                  w.OpenLeads,
                  a.AgentID;

        -- 4. Create the lead ------------------------------------------
        INSERT INTO dbo.Leads
            (HomeownerID, ServiceID, CityID, ZipCode, Description, Urgency, Source, Status,
             AssignedAgentID, ConsentGiven, ConsentVersion, ConsentAt, IsSynthetic)
        VALUES
            (@HomeownerID, @ServiceID, @CityID, @ZipCode, @Description, @Urgency, @Source, 'New',
             @AgentID, @ConsentGiven, @ConsentVersion, SYSUTCDATETIME(), @IsSynthetic);

        SET @NewLeadID = SCOPE_IDENTITY();

        -- 5. Audit trail ----------------------------------------------
        INSERT INTO dbo.LeadActivities (LeadID, AgentID, ActivityType, Notes)
        VALUES (@NewLeadID, NULL, 'StatusChange',
                CONCAT('Lead created from ', @Source,
                       CASE WHEN @AgentID IS NULL THEN '; no agent available, waiting for admin.'
                            ELSE '; auto-assigned to agent #' + CONVERT(VARCHAR(10), @AgentID) + '.' END));

        COMMIT TRANSACTION;

        SELECT * FROM dbo.vw_LeadDetails WHERE LeadID = @NewLeadID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;   -- re-raise the original error to the caller (API)
    END CATCH
END
GO

/* =====================================================================
   usp_UpdateLeadStatus
   Moves a lead through its life cycle and logs the change.
   Opt-out rule: 'DoNotContact' flags the homeowner and closes every
   other open lead from the same homeowner.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_UpdateLeadStatus
    @LeadID     INT,
    @NewStatus  VARCHAR(20),
    @AgentID    INT            = NULL,
    @Notes      NVARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @OldStatus VARCHAR(20), @HomeownerID INT;

    BEGIN TRY
        IF @NewStatus NOT IN ('New', 'Contacting', 'Qualified', 'Unqualified', 'Closed', 'DoNotContact', 'Assigned')
            THROW 50012, 'Invalid lead status.', 1;

        IF @NewStatus = 'Assigned'
            THROW 50013, 'Use usp_AssignLeadToContractor to assign a lead to a contractor.', 1;

        BEGIN TRANSACTION;

        SELECT @OldStatus = Status, @HomeownerID = HomeownerID
          FROM dbo.Leads WITH (UPDLOCK, HOLDLOCK)
         WHERE LeadID = @LeadID;

        IF @OldStatus IS NULL
            THROW 50010, 'Lead not found.', 1;

        IF @OldStatus = 'DoNotContact'
            THROW 50011, 'Lead is marked Do Not Contact; its status cannot change.', 1;

        UPDATE dbo.Leads
           SET Status = @NewStatus, UpdatedAt = SYSUTCDATETIME()
         WHERE LeadID = @LeadID;

        IF @NewStatus = 'DoNotContact'
        BEGIN
            UPDATE dbo.Homeowners SET DoNotContact = 1 WHERE HomeownerID = @HomeownerID;

            UPDATE dbo.Leads
               SET Status = 'DoNotContact', UpdatedAt = SYSUTCDATETIME()
             WHERE HomeownerID = @HomeownerID
               AND Status IN ('New', 'Contacting', 'Qualified');
        END

        INSERT INTO dbo.LeadActivities (LeadID, AgentID, ActivityType, Outcome, Notes)
        VALUES (@LeadID, @AgentID, 'StatusChange',
                CASE @NewStatus WHEN 'DoNotContact' THEN 'OptOut'
                                WHEN 'Qualified'    THEN 'Qualified' END,
                CONCAT(@OldStatus, ' -> ', @NewStatus,
                       CASE WHEN @Notes IS NULL THEN '' ELSE ': ' + @Notes END));

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* =====================================================================
   usp_AssignLeadToContractor
   Distributes a QUALIFIED lead to a contractor.

   Rules
     - Homeowner must not be Do Not Contact.
     - Shared leads: max 3 contractors. Exclusive leads: exactly 1.
     - Contractor must offer the service AND cover the city.
     - Contractor must be a customer (PipelineStatus Trial / ClosedWon).
     - AUTO mode (@ContractorID = NULL): picks a subscribed contractor
       with remaining monthly capacity, least-served first (fairness).
     - MANUAL mode: if the contractor has no subscription capacity the
       lead is sold pay-per-lead at the service's default price
       (x2 when exclusive).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_AssignLeadToContractor
    @LeadID        INT,
    @ContractorID  INT = NULL,   -- NULL = automatic selection
    @IsExclusive   BIT = 0,
    @AgentID       INT = NULL,   -- who performed the assignment (audit)
    @AssignmentID  INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MaxSharedContractors INT = 3;
    DECLARE @MonthStart DATETIME2(0) = DATEFROMPARTS(YEAR(SYSUTCDATETIME()), MONTH(SYSUTCDATETIME()), 1);

    DECLARE @Status VARCHAR(20), @ServiceID INT, @CityID INT, @DNC BIT,
            @ActiveCount INT, @HasExclusive INT,
            @ChosenContractorID INT, @SubscriptionID INT, @Price DECIMAL(10,2);

    DECLARE @Eligible TABLE
    (
        ContractorID           INT      NOT NULL PRIMARY KEY,
        SubscriptionID         INT      NULL,
        IncludesExclusiveLeads BIT      NULL,
        LeadsPerMonth          SMALLINT NULL,
        UsedThisMonth          INT      NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Lock the lead row so two agents cannot distribute it at the same time.
        SELECT @Status = l.Status, @ServiceID = l.ServiceID, @CityID = l.CityID, @DNC = h.DoNotContact
          FROM dbo.Leads l WITH (UPDLOCK, HOLDLOCK)
          JOIN dbo.Homeowners h ON h.HomeownerID = l.HomeownerID
         WHERE l.LeadID = @LeadID;

        IF @Status IS NULL
            THROW 50020, 'Lead not found.', 1;
        IF @DNC = 1
            THROW 50021, 'Homeowner opted out (Do Not Contact). The lead cannot be distributed.', 1;
        IF @Status NOT IN ('Qualified', 'Assigned')
            THROW 50022, 'Only Qualified leads can be distributed to contractors.', 1;

        SELECT @ActiveCount  = COUNT(*),
               @HasExclusive = ISNULL(MAX(CONVERT(INT, IsExclusive)), 0)
          FROM dbo.LeadAssignments
         WHERE LeadID = @LeadID AND Status <> 'Refunded';

        IF @HasExclusive = 1
            THROW 50023, 'This lead was sold as exclusive and cannot be shared.', 1;
        IF @IsExclusive = 1 AND @ActiveCount > 0
            THROW 50023, 'This lead was already shared; it cannot be sold as exclusive.', 1;
        IF @ActiveCount >= @MaxSharedContractors
            THROW 50024, 'This lead already reached the maximum number of contractors (3).', 1;

        -- Contractors that serve this service + city and do not have this lead yet.
        INSERT INTO @Eligible (ContractorID, SubscriptionID, IncludesExclusiveLeads, LeadsPerMonth, UsedThisMonth)
        SELECT ct.ContractorID, sub.SubscriptionID, sub.IncludesExclusiveLeads, sub.LeadsPerMonth,
               ISNULL(usage.Used, 0)
          FROM dbo.Contractors ct
          JOIN dbo.ContractorServices     cs ON cs.ContractorID = ct.ContractorID AND cs.ServiceID = @ServiceID
          JOIN dbo.ContractorServiceAreas sa ON sa.ContractorID = ct.ContractorID AND sa.CityID    = @CityID
          OUTER APPLY ( SELECT TOP (1) s.SubscriptionID, p.IncludesExclusiveLeads, p.LeadsPerMonth
                          FROM dbo.ContractorSubscriptions s
                          JOIN dbo.SubscriptionPlans p ON p.PlanID = s.PlanID
                         WHERE s.ContractorID = ct.ContractorID
                           AND s.Status IN ('Trial', 'Active')
                         ORDER BY s.StartDate DESC ) sub
          OUTER APPLY ( SELECT COUNT(*) AS Used
                          FROM dbo.LeadAssignments la
                         WHERE la.SubscriptionID = sub.SubscriptionID
                           AND la.Status <> 'Refunded'
                           AND la.AssignedAt >= @MonthStart ) usage
         WHERE ct.PipelineStatus IN ('Trial', 'ClosedWon')
           AND NOT EXISTS ( SELECT 1 FROM dbo.LeadAssignments x
                             WHERE x.LeadID = @LeadID AND x.ContractorID = ct.ContractorID );

        IF @ContractorID IS NULL
        BEGIN
            -- AUTO: subscribed contractors with capacity, least-served first.
            SELECT TOP (1) @ChosenContractorID = ContractorID,
                           @SubscriptionID     = SubscriptionID
              FROM @Eligible
             WHERE SubscriptionID IS NOT NULL
               AND UsedThisMonth < LeadsPerMonth
               AND (@IsExclusive = 0 OR IncludesExclusiveLeads = 1)
             ORDER BY UsedThisMonth, ContractorID;

            IF @ChosenContractorID IS NULL
                THROW 50025, 'No subscribed contractor with remaining capacity serves this lead.', 1;
        END
        ELSE
        BEGIN
            -- MANUAL: use the subscription only if it has capacity, otherwise pay-per-lead.
            SELECT @ChosenContractorID = ContractorID,
                   @SubscriptionID = CASE WHEN SubscriptionID IS NOT NULL
                                           AND UsedThisMonth < LeadsPerMonth
                                           AND (@IsExclusive = 0 OR IncludesExclusiveLeads = 1)
                                          THEN SubscriptionID END
              FROM @Eligible
             WHERE ContractorID = @ContractorID;

            IF @ChosenContractorID IS NULL
                THROW 50026, 'Contractor is not eligible: wrong service/area, not a customer, or already has this lead.', 1;
        END

        SET @Price = CASE WHEN @SubscriptionID IS NOT NULL THEN 0
                          ELSE (SELECT DefaultLeadPrice FROM dbo.Services WHERE ServiceID = @ServiceID)
                               * CASE WHEN @IsExclusive = 1 THEN 2 ELSE 1 END
                     END;

        INSERT INTO dbo.LeadAssignments (LeadID, ContractorID, SubscriptionID, IsExclusive, Price, Status)
        VALUES (@LeadID, @ChosenContractorID, @SubscriptionID, @IsExclusive, @Price, 'Sent');

        SET @AssignmentID = SCOPE_IDENTITY();

        UPDATE dbo.Leads
           SET Status = 'Assigned', UpdatedAt = SYSUTCDATETIME()
         WHERE LeadID = @LeadID;

        INSERT INTO dbo.LeadActivities (LeadID, AgentID, ActivityType, Notes)
        VALUES (@LeadID, @AgentID, 'StatusChange',
                CONCAT('Distributed to contractor #', @ChosenContractorID,
                       CASE WHEN @IsExclusive = 1 THEN ' (exclusive)' ELSE ' (shared)' END,
                       CASE WHEN @SubscriptionID IS NULL
                            THEN '; pay-per-lead $' + CONVERT(VARCHAR(20), @Price)
                            ELSE '; covered by subscription #' + CONVERT(VARCHAR(10), @SubscriptionID) END,
                       '.'));

        COMMIT TRANSACTION;

        SELECT la.AssignmentID, la.LeadID, l.LeadCode, ct.BusinessName,
               la.IsExclusive, la.Price, la.SubscriptionID, la.Status, la.AssignedAt
          FROM dbo.LeadAssignments la
          JOIN dbo.Leads       l  ON l.LeadID        = la.LeadID
          JOIN dbo.Contractors ct ON ct.ContractorID = la.ContractorID
         WHERE la.AssignmentID = @AssignmentID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* =====================================================================
   usp_LogContractorActivity
   Records a sales touch with a contractor and updates the pipeline:
   attempt counter, last contact, next follow-up and (optionally) status.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.usp_LogContractorActivity
    @ContractorID       INT,
    @AgentID            INT            = NULL,
    @ActivityType       VARCHAR(20),
    @Outcome            VARCHAR(20)    = NULL,
    @Notes              NVARCHAR(1000) = NULL,
    @NewPipelineStatus  VARCHAR(20)    = NULL,
    @FollowUpAt         DATETIME2(0)   = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM dbo.Contractors WHERE ContractorID = @ContractorID)
            THROW 50030, 'Contractor not found.', 1;

        BEGIN TRANSACTION;

        INSERT INTO dbo.ContractorActivities (ContractorID, AgentID, ActivityType, Outcome, Notes, FollowUpAt)
        VALUES (@ContractorID, @AgentID, @ActivityType, @Outcome, @Notes, @FollowUpAt);

        UPDATE dbo.Contractors
           SET ContactAttempts = ContactAttempts
                                 + CASE WHEN @ActivityType IN ('Call', 'Email', 'SMS') THEN 1 ELSE 0 END,
               LastContactAt   = CASE WHEN @ActivityType IN ('Call', 'Email', 'SMS', 'Meeting')
                                      THEN SYSUTCDATETIME() ELSE LastContactAt END,
               NextFollowUpAt  = COALESCE(@FollowUpAt, NextFollowUpAt),
               PipelineStatus  = COALESCE(@NewPipelineStatus, PipelineStatus),
               UpdatedAt       = SYSUTCDATETIME()
         WHERE ContractorID = @ContractorID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

PRINT 'Stored procedures created.';
GO
