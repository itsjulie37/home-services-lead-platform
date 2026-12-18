/* =====================================================================
   Home Services Lead Management Platform
   File    : database/tests/verify_database.sql
   Purpose : Automated checks for the schema, seed data and business
             rules. Run it after run_all.sql.

   How it works
     - Each test writes PASS/FAIL into the table variable @Results.
       (Table variables are NOT undone by ROLLBACK, so results survive
       even when a test rolls back its own changes.)
     - "Happy path" tests run inside BEGIN TRAN ... ROLLBACK, so the
       demo data is never changed.
     - "Error" tests expect a specific error number from a procedure.
     - The whole file is ONE batch (no GO) so @Results stays alive.

   Reading the output: procedures also return their own result grids.
   The LAST two grids are the test report and the summary.
   ===================================================================== */

USE Home_leads;
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @Results TABLE (TestID VARCHAR(5), TestName NVARCHAR(120), Passed BIT, Detail NVARCHAR(400));

DECLARE @NewLeadID INT, @AssignmentID INT, @Count1 INT, @Count2 INT,
        @Lead1 INT, @Lead2 INT, @Lead3 INT, @Lead9 INT, @Lead16 INT, @Lead19 INT, @Lead20 INT, @Lead22 INT,
        @GulfCoastID INT, @SunshineID INT, @DesertID INT, @ApexID INT, @GrowthPlanID INT;

-- Look up demo rows by natural keys (never assume IDENTITY numbers).
SELECT @Lead1  = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-11-02T09:15:00';  -- Emily, roofing, assigned (shared)
SELECT @Lead2  = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-11-03T14:40:00';  -- Michael, plumbing, qualified
SELECT @Lead3  = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-11-04T11:05:00';  -- Sophia, HVAC, exclusive
SELECT @Lead9  = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-11-14T08:30:00';  -- Chloe, Tucson plumbing (no customer)
SELECT @Lead16 = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-11-28T09:00:00';  -- Henry, Do Not Contact
SELECT @Lead19 = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-12-05T08:45:00';  -- Aria, New (not qualified)
SELECT @Lead20 = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-12-07T06:20:00';  -- Samuel, Tampa plumbing, qualified
SELECT @Lead22 = LeadID FROM dbo.Leads WHERE CreatedAt = '2026-12-10T13:00:00';  -- Michael, second request

SELECT @GulfCoastID = ContractorID FROM dbo.Contractors WHERE BusinessName = N'Gulf Coast Plumbing';
SELECT @SunshineID  = ContractorID FROM dbo.Contractors WHERE BusinessName = N'Sunshine Roofing Co';
SELECT @DesertID    = ContractorID FROM dbo.Contractors WHERE BusinessName = N'Desert Comfort HVAC';
SELECT @ApexID      = ContractorID FROM dbo.Contractors WHERE BusinessName = N'Apex Roofing Solutions';
SELECT @GrowthPlanID = PlanID      FROM dbo.SubscriptionPlans WHERE PlanName = N'Growth';

/* =====================================================================
   A. SEED DATA SANITY
   ===================================================================== */
INSERT INTO @Results
SELECT 'A01', N'Seed row counts (20 homeowners, 25 leads, 12 contractors)',
       CASE WHEN (SELECT COUNT(*) FROM dbo.Homeowners)  = 20
             AND (SELECT COUNT(*) FROM dbo.Leads)       = 25
             AND (SELECT COUNT(*) FROM dbo.Contractors) = 12 THEN 1 ELSE 0 END,
       CONCAT('Homeowners=', (SELECT COUNT(*) FROM dbo.Homeowners),
              ', Leads=', (SELECT COUNT(*) FROM dbo.Leads),
              ', Contractors=', (SELECT COUNT(*) FROM dbo.Contractors));

INSERT INTO @Results
SELECT 'A02', N'All people/business rows are flagged synthetic',
       CASE WHEN NOT EXISTS (SELECT 1 FROM dbo.Homeowners  WHERE IsSynthetic = 0)
             AND NOT EXISTS (SELECT 1 FROM dbo.Leads       WHERE IsSynthetic = 0)
             AND NOT EXISTS (SELECT 1 FROM dbo.Contractors WHERE IsSynthetic = 0) THEN 1 ELSE 0 END,
       N'IsSynthetic must be 1 everywhere';

INSERT INTO @Results
SELECT 'A03', N'Only reserved example.com emails and 555-01xx phones are used',
       CASE WHEN NOT EXISTS (SELECT 1 FROM dbo.Homeowners  WHERE Email NOT LIKE '%@example.com' OR Phone NOT LIKE '%-555-01__')
             AND NOT EXISTS (SELECT 1 FROM dbo.Contractors WHERE Email NOT LIKE '%@example.com' OR Phone NOT LIKE '%-555-01__')
             AND NOT EXISTS (SELECT 1 FROM dbo.Users       WHERE Email NOT LIKE '%@example.com') THEN 1 ELSE 0 END,
       N'Prevents real contact data from entering the public repo';

INSERT INTO @Results
SELECT 'A04', N'LeadCode is generated as LEAD-YYYY-NNNNN',
       CASE WHEN NOT EXISTS (SELECT 1 FROM dbo.Leads
                              WHERE LeadCode NOT LIKE 'LEAD-[0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9]') THEN 1 ELSE 0 END,
       (SELECT TOP (1) LeadCode FROM dbo.Leads ORDER BY LeadID);

/* =====================================================================
   B. CONSTRAINTS (the database itself rejects bad data)
   ===================================================================== */
BEGIN TRY
    INSERT INTO dbo.Homeowners (FirstName, LastName, Phone, CityID, ZipCode)
    VALUES (N'Bad', N'Zip', '+1-214-555-0199', (SELECT MIN(CityID) FROM dbo.Cities), 'ABCDE');
    DELETE FROM dbo.Homeowners WHERE LastName = N'Zip' AND FirstName = N'Bad';
    INSERT INTO @Results VALUES ('B01', N'CHECK rejects an invalid ZIP code', 0, N'Insert was accepted');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('B01', N'CHECK rejects an invalid ZIP code',
                                 CASE WHEN ERROR_NUMBER() = 547 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    INSERT INTO dbo.ContractorSubscriptions (ContractorID, PlanID, Status, StartDate, RenewalDate)
    VALUES (@ApexID, @GrowthPlanID, 'Active', '2026-12-01', '2027-01-01');
    DELETE FROM dbo.ContractorSubscriptions WHERE ContractorID = @ApexID AND StartDate = '2026-12-01';
    INSERT INTO @Results VALUES ('B02', N'A contractor cannot have two open subscriptions', 0, N'Insert was accepted');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('B02', N'A contractor cannot have two open subscriptions',
                                 CASE WHEN ERROR_NUMBER() IN (2601, 2627) THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

/* =====================================================================
   C. usp_CreateLead
   ===================================================================== */
BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Test', @LastName = N'NoConsent', @Phone = '+1-214-555-0198',
         @StateCode = 'TX', @CityName = N'Dallas', @ZipCode = '75201', @ServiceName = N'Plumbing',
         @Description = N'Test lead without consent.', @ConsentGiven = 0, @ConsentVersion = 'v1.0-2026-11';
    INSERT INTO @Results VALUES ('C01', N'Lead without consent is rejected', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C01', N'Lead without consent is rejected',
                                 CASE WHEN ERROR_NUMBER() = 50001 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Test', @LastName = N'Area', @Phone = '+1-310-555-0197',
         @StateCode = 'CA', @CityName = N'Los Angeles', @ZipCode = '90001', @ServiceName = N'Plumbing',
         @Description = N'Test lead outside the service area.', @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11';
    INSERT INTO @Results VALUES ('C02', N'Lead outside supported area is rejected', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C02', N'Lead outside supported area is rejected',
                                 CASE WHEN ERROR_NUMBER() = 50002 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Test', @LastName = N'Service', @Phone = '+1-214-555-0196',
         @StateCode = 'TX', @CityName = N'Dallas', @ZipCode = '75201', @ServiceName = N'Pool Cleaning',
         @Description = N'Test lead with an unknown service.', @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11';
    INSERT INTO @Results VALUES ('C03', N'Unknown service is rejected', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C03', N'Unknown service is rejected',
                                 CASE WHEN ERROR_NUMBER() = 50003 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Henry', @LastName = N'Wright', @Email = N'henry.wright@example.com',
         @Phone = '+1-602-555-0116', @StateCode = 'AZ', @CityName = N'Phoenix', @ZipCode = '85016',
         @ServiceName = N'Roofing', @Description = N'Trying to submit again after opting out.',
         @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11';
    INSERT INTO @Results VALUES ('C04', N'Opted-out homeowner is blocked for manual review', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C04', N'Opted-out homeowner is blocked for manual review',
                                 CASE WHEN ERROR_NUMBER() = 50004 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

-- C05 happy path (rolled back)
BEGIN TRANSACTION;
BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Taylor', @LastName = N'Morgan', @Email = N'taylor.morgan@example.com',
         @Phone = '+1-214-555-0190', @StateCode = 'TX', @CityName = N'Dallas', @ZipCode = '75206',
         @ServiceName = N'Plumbing', @Description = N'Toilet keeps running and the tank leaks.',
         @Urgency = 'High', @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11', @NewLeadID = @NewLeadID OUTPUT;

    INSERT INTO @Results
    SELECT 'C05', N'New lead is created, coded, auto-assigned to the TX agent and logged',
           CASE WHEN l.Status = 'New'
                 AND l.LeadCode LIKE 'LEAD-____-_____'
                 AND u.Email = N'marcus.lee@example.com'
                 AND EXISTS (SELECT 1 FROM dbo.LeadActivities la WHERE la.LeadID = l.LeadID) THEN 1 ELSE 0 END,
           CONCAT(l.LeadCode, ' -> ', u.Email)
      FROM dbo.Leads l
      LEFT JOIN dbo.Agents a ON a.AgentID = l.AssignedAgentID
      LEFT JOIN dbo.Users  u ON u.UserID  = a.UserID
     WHERE l.LeadID = @NewLeadID;
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C05', N'New lead is created, coded, auto-assigned and logged', 0, ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

-- C06 returning homeowner is reused, not duplicated (rolled back)
SELECT @Count1 = COUNT(*) FROM dbo.Homeowners;
BEGIN TRANSACTION;
BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Emily', @LastName = N'Carter', @Email = N'emily.carter@example.com',
         @Phone = '+1-214-555-0101', @StateCode = 'TX', @CityName = N'Dallas', @ZipCode = '75201',
         @ServiceName = N'Painting', @Description = N'Repaint the front door and window trim.',
         @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11';
    SELECT @Count2 = COUNT(*) FROM dbo.Homeowners;
    INSERT INTO @Results VALUES ('C06', N'Returning homeowner is reused (no duplicate person)',
                                 CASE WHEN @Count1 = @Count2 THEN 1 ELSE 0 END,
                                 CONCAT('Before=', @Count1, ', After=', @Count2));
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('C06', N'Returning homeowner is reused (no duplicate person)', 0, ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

/* =====================================================================
   D. usp_AssignLeadToContractor
   ===================================================================== */
-- D01 automatic distribution (rolled back)
BEGIN TRANSACTION;
BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead20, @AssignmentID = @AssignmentID OUTPUT;

    INSERT INTO @Results
    SELECT 'D01', N'Auto-assign picks the eligible subscribed contractor (Tampa plumbing -> BlueWave)',
           CASE WHEN ct.BusinessName = N'BlueWave Plumbing' AND la.Price = 0 AND la.SubscriptionID IS NOT NULL
                 AND l.Status = 'Assigned' THEN 1 ELSE 0 END,
           CONCAT(ct.BusinessName, ', price=', la.Price)
      FROM dbo.LeadAssignments la
      JOIN dbo.Contractors ct ON ct.ContractorID = la.ContractorID
      JOIN dbo.Leads l        ON l.LeadID        = la.LeadID
     WHERE la.AssignmentID = @AssignmentID;
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D01', N'Auto-assign picks the eligible subscribed contractor', 0, ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

-- D02 full flow: create -> qualify -> sell pay-per-lead (rolled back)
BEGIN TRANSACTION;
BEGIN TRY
    EXEC dbo.usp_CreateLead @FirstName = N'Jordan', @LastName = N'Price', @Email = N'jordan.price@example.com',
         @Phone = '+1-214-555-0191', @StateCode = 'TX', @CityName = N'Dallas', @ZipCode = '75208',
         @ServiceName = N'Plumbing', @Description = N'Low water pressure in the whole house.',
         @ConsentGiven = 1, @ConsentVersion = 'v1.0-2026-11', @NewLeadID = @NewLeadID OUTPUT;
    EXEC dbo.usp_UpdateLeadStatus @LeadID = @NewLeadID, @NewStatus = 'Qualified', @Notes = N'Test qualification';
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @NewLeadID, @ContractorID = @GulfCoastID,
         @AssignmentID = @AssignmentID OUTPUT;

    INSERT INTO @Results
    SELECT 'D02', N'Manual sale to a contractor without plan is pay-per-lead ($40 plumbing)',
           CASE WHEN la.SubscriptionID IS NULL AND la.Price = 40.00 THEN 1 ELSE 0 END,
           CONCAT('price=', la.Price)
      FROM dbo.LeadAssignments la
     WHERE la.AssignmentID = @AssignmentID;
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D02', N'Manual sale to a contractor without plan is pay-per-lead', 0, ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead9;
    INSERT INTO @Results VALUES ('D03', N'No eligible contractor -> clear error', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D03', N'No eligible contractor -> clear error',
                                 CASE WHEN ERROR_NUMBER() = 50025 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead3;
    INSERT INTO @Results VALUES ('D04', N'Exclusive lead cannot be shared', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D04', N'Exclusive lead cannot be shared',
                                 CASE WHEN ERROR_NUMBER() = 50023 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead16;
    INSERT INTO @Results VALUES ('D05', N'Do Not Contact lead cannot be distributed', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D05', N'Do Not Contact lead cannot be distributed',
                                 CASE WHEN ERROR_NUMBER() = 50021 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead19;
    INSERT INTO @Results VALUES ('D06', N'Unqualified (New) lead cannot be distributed', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D06', N'Unqualified (New) lead cannot be distributed',
                                 CASE WHEN ERROR_NUMBER() = 50022 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead20, @ContractorID = @GulfCoastID;
    INSERT INTO @Results VALUES ('D07', N'Contractor outside service area is rejected', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D07', N'Contractor outside service area is rejected',
                                 CASE WHEN ERROR_NUMBER() = 50026 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

-- D08 max 3 contractors: add 2 fake assignments directly, test, then clean up.
INSERT INTO dbo.LeadAssignments (LeadID, ContractorID, Price, Status)
VALUES (@Lead1, @SunshineID, 0, 'Sent'), (@Lead1, @DesertID, 0, 'Sent');
BEGIN TRY
    EXEC dbo.usp_AssignLeadToContractor @LeadID = @Lead1;
    INSERT INTO @Results VALUES ('D08', N'A shared lead is sold to at most 3 contractors', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('D08', N'A shared lead is sold to at most 3 contractors',
                                 CASE WHEN ERROR_NUMBER() = 50024 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;
DELETE FROM dbo.LeadAssignments
 WHERE LeadID = @Lead1 AND ContractorID IN (@SunshineID, @DesertID);

/* =====================================================================
   E. usp_UpdateLeadStatus
   ===================================================================== */
-- E01 opt-out cascades to the homeowner's other open leads (rolled back)
BEGIN TRANSACTION;
BEGIN TRY
    EXEC dbo.usp_UpdateLeadStatus @LeadID = @Lead22, @NewStatus = 'DoNotContact', @Notes = N'Test opt-out';

    INSERT INTO @Results
    SELECT 'E01', N'Opt-out flags the homeowner and closes their other open leads',
           CASE WHEN h.DoNotContact = 1
                 AND (SELECT Status FROM dbo.Leads WHERE LeadID = @Lead2) = 'DoNotContact' THEN 1 ELSE 0 END,
           CONCAT('Homeowner DNC=', h.DoNotContact)
      FROM dbo.Leads l
      JOIN dbo.Homeowners h ON h.HomeownerID = l.HomeownerID
     WHERE l.LeadID = @Lead22;
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('E01', N'Opt-out flags the homeowner and closes their other open leads', 0, ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

BEGIN TRY
    EXEC dbo.usp_UpdateLeadStatus @LeadID = @Lead16, @NewStatus = 'Contacting';
    INSERT INTO @Results VALUES ('E02', N'Do Not Contact status is locked', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('E02', N'Do Not Contact status is locked',
                                 CASE WHEN ERROR_NUMBER() = 50011 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.usp_UpdateLeadStatus @LeadID = @Lead2, @NewStatus = 'Assigned';
    INSERT INTO @Results VALUES ('E03', N'Assigned status can only be set by the distribution procedure', 0, N'No error raised');
END TRY
BEGIN CATCH
    INSERT INTO @Results VALUES ('E03', N'Assigned status can only be set by the distribution procedure',
                                 CASE WHEN ERROR_NUMBER() = 50013 THEN 1 ELSE 0 END, ERROR_MESSAGE());
END CATCH;

/* =====================================================================
   REPORT
   ===================================================================== */
SELECT TestID,
       TestName,
       CASE Passed WHEN 1 THEN 'PASS' ELSE 'FAIL' END AS Result,
       Detail
  FROM @Results
 ORDER BY TestID;

SELECT COUNT(*)                                   AS TotalTests,
       SUM(CASE WHEN Passed = 1 THEN 1 ELSE 0 END) AS Passed,
       SUM(CASE WHEN Passed = 0 THEN 1 ELSE 0 END) AS Failed
  FROM @Results;
