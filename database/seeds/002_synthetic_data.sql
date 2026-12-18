/* =====================================================================
   Home Services Lead Management Platform
   File    : database/seeds/002_synthetic_data.sql
   Purpose : Realistic but 100% FICTIONAL demo data.

   Synthetic data rules (see docs/DATA_POLICY.md):
     - Names are invented.
     - Emails use the reserved domain example.com.
     - Phone numbers use the 555-0100..555-0199 range, reserved for
       fiction in the North American Numbering Plan.
     - Every person/business row has IsSynthetic = 1.

   Technique: rows are inserted from VALUES lists and JOINed on natural
   keys (email, phone, names), so the script never depends on IDENTITY
   numbers.
   ===================================================================== */

USE Home_leads;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;   -- required by filtered / computed-column indexes
GO

/* ---------------------------------------------------------------------
   1. Internal team (users + agent profiles)
   --------------------------------------------------------------------- */
INSERT INTO dbo.Users (FirstName, LastName, Email, Role, CreatedAt)
VALUES (N'Olivia', N'Hart',    N'olivia.hart@example.com',   'Admin',      '2026-10-01T13:00:00'),
       (N'Marcus', N'Lee',     N'marcus.lee@example.com',    'LeadAgent',  '2026-10-01T13:05:00'),
       (N'Sofia',  N'Ramirez', N'sofia.ramirez@example.com', 'LeadAgent',  '2026-10-01T13:10:00'),
       (N'Ethan',  N'Walsh',   N'ethan.walsh@example.com',   'LeadAgent',  '2026-10-01T13:15:00'),
       (N'Grace',  N'Kim',     N'grace.kim@example.com',     'SalesAgent', '2026-10-01T13:20:00'),
       (N'Diego',  N'Ortiz',   N'diego.ortiz@example.com',   'SalesAgent', '2026-10-01T13:25:00');

INSERT INTO dbo.Agents (UserID, HomeStateID, MaxActiveLeads)
SELECT u.UserID, s.StateID, v.MaxActiveLeads
  FROM (VALUES (N'marcus.lee@example.com',    'TX', 25),
               (N'sofia.ramirez@example.com', 'FL', 25),
               (N'ethan.walsh@example.com',   'AZ', 20),
               (N'grace.kim@example.com',     NULL, 40),
               (N'diego.ortiz@example.com',   NULL, 40)) AS v (Email, StateCode, MaxActiveLeads)
  JOIN dbo.Users u       ON u.Email = v.Email
  LEFT JOIN dbo.States s ON s.StateCode = v.StateCode;
GO

/* ---------------------------------------------------------------------
   2. Homeowners (20)
   --------------------------------------------------------------------- */
INSERT INTO dbo.Homeowners
    (FirstName, LastName, Email, Phone, CityID, ZipCode, PreferredContactTime, DoNotContact, CreatedAt)
SELECT v.FirstName, v.LastName, v.Email, v.Phone, c.CityID, v.ZipCode, v.ContactTime, v.DNC, v.CreatedAt
  FROM (VALUES
    (N'Emily',    N'Carter',   N'emily.carter@example.com',   '+1-214-555-0101', 'TX', N'Dallas',    '75201', 'Morning',   0, '2026-11-02T09:15:00'),
    (N'Michael',  N'Brooks',   N'michael.brooks@example.com', '+1-305-555-0102', 'FL', N'Miami',     '33101', 'Afternoon', 0, '2026-11-03T14:40:00'),
    (N'Sophia',   N'Bennett',  N'sophia.bennett@example.com', '+1-602-555-0103', 'AZ', N'Phoenix',   '85004', 'Anytime',   0, '2026-11-04T11:05:00'),
    (N'Daniel',   N'Foster',   N'daniel.foster@example.com',  '+1-404-555-0104', 'GA', N'Atlanta',   '30303', 'Evening',   0, '2026-11-05T16:20:00'),
    (N'Ava',      N'Thompson', N'ava.thompson@example.com',   '+1-713-555-0105', 'TX', N'Houston',   '77002', 'Morning',   0, '2026-11-07T10:00:00'),
    (N'Noah',     N'Patel',    N'noah.patel@example.com',     '+1-512-555-0106', 'TX', N'Austin',    '78701', 'Afternoon', 0, '2026-11-09T13:30:00'),
    (N'Mia',      N'Robinson', N'mia.robinson@example.com',   '+1-407-555-0107', 'FL', N'Orlando',   '32801', 'Anytime',   0, '2026-11-10T09:45:00'),
    (N'Liam',     N'Turner',   N'liam.turner@example.com',    '+1-813-555-0108', 'FL', N'Tampa',     '33602', 'Morning',   0, '2026-11-12T15:10:00'),
    (N'Chloe',    N'Adams',    N'chloe.adams@example.com',    '+1-520-555-0109', 'AZ', N'Tucson',    '85701', 'Evening',   0, '2026-11-14T08:30:00'),
    (N'Benjamin', N'Clark',    NULL,                          '+1-912-555-0110', 'GA', N'Savannah',  '31401', 'Afternoon', 0, '2026-11-16T12:00:00'),
    (N'Harper',   N'Lewis',    N'harper.lewis@example.com',   '+1-704-555-0111', 'NC', N'Charlotte', '28202', 'Anytime',   0, '2026-11-18T17:25:00'),
    (N'Lucas',    N'Walker',   N'lucas.walker@example.com',   '+1-919-555-0112', 'NC', N'Raleigh',   '27601', 'Morning',   0, '2026-11-20T10:50:00'),
    (N'Ella',     N'Young',    N'ella.young@example.com',     '+1-214-555-0113', 'TX', N'Dallas',    '75204', 'Evening',   0, '2026-11-22T19:05:00'),
    (N'James',    N'Hall',     N'james.hall@example.com',     '+1-713-555-0114', 'TX', N'Houston',   '77004', 'Anytime',   0, '2026-11-24T11:40:00'),
    (N'Zoe',      N'King',     N'zoe.king@example.com',       '+1-305-555-0115', 'FL', N'Miami',     '33130', 'Afternoon', 0, '2026-11-26T14:15:00'),
    (N'Henry',    N'Wright',   N'henry.wright@example.com',   '+1-602-555-0116', 'AZ', N'Phoenix',   '85016', 'Morning',   1, '2026-11-28T09:00:00'),
    (N'Lily',     N'Scott',    N'lily.scott@example.com',     '+1-404-555-0117', 'GA', N'Atlanta',   '30309', 'Anytime',   0, '2026-12-01T07:55:00'),
    (N'Jack',     N'Green',    N'jack.green@example.com',     '+1-407-555-0118', 'FL', N'Orlando',   '32803', 'Evening',   0, '2026-12-03T18:30:00'),
    (N'Aria',     N'Baker',    N'aria.baker@example.com',     '+1-512-555-0119', 'TX', N'Austin',    '78704', 'Morning',   0, '2026-12-05T08:45:00'),
    (N'Samuel',   N'Nelson',   N'samuel.nelson@example.com',  '+1-813-555-0120', 'FL', N'Tampa',     '33606', 'Anytime',   0, '2026-12-07T06:20:00')
  ) AS v (FirstName, LastName, Email, Phone, StateCode, CityName, ZipCode, ContactTime, DNC, CreatedAt)
  JOIN dbo.States s ON s.StateCode = v.StateCode
  JOIN dbo.Cities c ON c.StateID = s.StateID AND c.CityName = v.CityName;
GO

/* ---------------------------------------------------------------------
   3. Leads (25) - several homeowners have more than one request
   --------------------------------------------------------------------- */
INSERT INTO dbo.Leads
    (HomeownerID, ServiceID, CityID, ZipCode, Description, Urgency, Source, Status,
     AssignedAgentID, ConsentGiven, ConsentVersion, ConsentAt, CreatedAt, UpdatedAt)
SELECT h.HomeownerID, sv.ServiceID, h.CityID, h.ZipCode, v.Description, v.Urgency, v.Source, v.Status,
       a.AgentID, 1, 'v1.0-2026-11', v.CreatedAt, v.CreatedAt,
       CASE WHEN v.Status = 'New' THEN NULL ELSE DATEADD(DAY, 1, CONVERT(DATETIME2(0), v.CreatedAt)) END
  FROM (VALUES
    ('+1-214-555-0101', N'Roofing',    N'Missing shingles after a hail storm; small leak in the attic.',      'High',      'GoogleAds', 'Assigned',     N'marcus.lee@example.com',    '2026-11-02T09:15:00'),
    ('+1-305-555-0102', N'Plumbing',   N'Kitchen sink drains very slowly; possible clog in the main pipe.',   'Normal',    'Website',   'Qualified',    N'sofia.ramirez@example.com', '2026-11-03T14:40:00'),
    ('+1-602-555-0103', N'HVAC',       N'AC unit is blowing warm air; inside temperature above 85 F.',        'Emergency', 'Phone',     'Assigned',     N'ethan.walsh@example.com',   '2026-11-04T11:05:00'),
    ('+1-404-555-0104', N'Electrical', N'Garage breaker trips every time the dryer runs.',                    'High',      'Facebook',  'Qualified',    N'ethan.walsh@example.com',   '2026-11-05T16:20:00'),
    ('+1-713-555-0105', N'Roofing',    N'Needs a roof inspection before listing the house for sale.',         'Normal',    'Website',   'Contacting',   N'marcus.lee@example.com',    '2026-11-07T10:00:00'),
    ('+1-512-555-0106', N'Remodeling', N'Bathroom remodel quote, about 80 sq ft, walk-in shower.',            'Low',       'GoogleAds', 'Assigned',     N'marcus.lee@example.com',    '2026-11-09T13:30:00'),
    ('+1-407-555-0107', N'HVAC',       N'Annual maintenance and thermostat replacement.',                     'Normal',    'Website',   'Unqualified',  N'sofia.ramirez@example.com', '2026-11-10T09:45:00'),
    ('+1-813-555-0108', N'Roofing',    N'Tile roof cracked by a fallen tree branch.',                         'High',      'Phone',     'Assigned',     N'sofia.ramirez@example.com', '2026-11-12T15:10:00'),
    ('+1-520-555-0109', N'Plumbing',   N'Water heater stopped producing hot water.',                          'High',      'GoogleAds', 'Qualified',    N'ethan.walsh@example.com',   '2026-11-14T08:30:00'),
    ('+1-912-555-0110', N'Painting',   N'Exterior painting for a two-story house.',                           'Low',       'Facebook',  'New',          N'ethan.walsh@example.com',   '2026-11-16T12:00:00'),
    ('+1-704-555-0111', N'Electrical', N'Install outdoor lighting along the driveway.',                       'Low',       'Website',   'Contacting',   N'ethan.walsh@example.com',   '2026-11-18T17:25:00'),
    ('+1-919-555-0112', N'HVAC',       N'Furnace makes a loud banging noise when it starts.',                 'Normal',    'Referral',  'Qualified',    N'ethan.walsh@example.com',   '2026-11-20T10:50:00'),
    ('+1-214-555-0113', N'Plumbing',   N'Leak under the bathroom sink; cabinet floor is wet.',                'Normal',    'Website',   'Assigned',     N'marcus.lee@example.com',    '2026-11-22T19:05:00'),
    ('+1-713-555-0114', N'Roofing',    N'Full roof replacement quote; shingle roof about 20 years old.',      'Normal',    'GoogleAds', 'Closed',       N'marcus.lee@example.com',    '2026-11-24T11:40:00'),
    ('+1-305-555-0115', N'Painting',   N'Interior painting, three bedrooms and hallway.',                     'Low',       'Facebook',  'Qualified',    N'sofia.ramirez@example.com', '2026-11-26T14:15:00'),
    ('+1-602-555-0116', N'Roofing',    N'Roof leak over the living room after heavy rain.',                   'Normal',    'GoogleAds', 'DoNotContact', N'ethan.walsh@example.com',   '2026-11-28T09:00:00'),
    ('+1-404-555-0117', N'HVAC',       N'Heat pump will not turn on; elderly resident at home.',              'Emergency', 'Phone',     'Assigned',     N'ethan.walsh@example.com',   '2026-12-01T07:55:00'),
    ('+1-407-555-0118', N'Remodeling', N'Replace kitchen cabinets and countertops.',                          'Normal',    'Website',   'Contacting',   N'sofia.ramirez@example.com', '2026-12-03T18:30:00'),
    ('+1-512-555-0119', N'Roofing',    N'Gutter and fascia board repair on the back of the house.',           'Normal',    'GoogleAds', 'New',          N'marcus.lee@example.com',    '2026-12-05T08:45:00'),
    ('+1-813-555-0120', N'Plumbing',   N'Main sewer line backing up into the shower.',                        'Emergency', 'Phone',     'Qualified',    N'sofia.ramirez@example.com', '2026-12-07T06:20:00'),
    ('+1-214-555-0101', N'HVAC',       N'AC tune-up and filter replacement before summer.',                   'Low',       'Website',   'New',          N'marcus.lee@example.com',    '2026-12-09T10:10:00'),
    ('+1-305-555-0102', N'Electrical', N'Install three ceiling fans with light kits.',                        'Low',       'Website',   'New',          N'sofia.ramirez@example.com', '2026-12-10T13:00:00'),
    ('+1-602-555-0103', N'Painting',   N'Paint the backyard fence and patio cover.',                          'Low',       'Facebook',  'Contacting',   N'ethan.walsh@example.com',   '2026-12-12T16:45:00'),
    ('+1-512-555-0106', N'Plumbing',   N'Garbage disposal replacement in the kitchen.',                       'Normal',    'GoogleAds', 'New',          N'marcus.lee@example.com',    '2026-12-14T11:20:00'),
    ('+1-407-555-0107', N'Roofing',    N'Storm damage inspection after strong winds.',                        'High',      'Phone',     'New',          N'sofia.ramirez@example.com', '2026-12-15T15:35:00')
  ) AS v (Phone, ServiceName, Description, Urgency, Source, Status, AgentEmail, CreatedAt)
  JOIN dbo.Homeowners h ON h.Phone       = v.Phone
  JOIN dbo.Services  sv ON sv.ServiceName = v.ServiceName
  JOIN dbo.Users      u ON u.Email       = v.AgentEmail
  JOIN dbo.Agents     a ON a.UserID      = u.UserID
 ORDER BY v.CreatedAt;   -- LeadIDs follow the submission order
GO

/* ---------------------------------------------------------------------
   4. Contractors (12) at different stages of the sales pipeline
   --------------------------------------------------------------------- */
INSERT INTO dbo.Contractors
    (BusinessName, ContactFirstName, ContactLastName, Email, Phone, CityID, LicenseNumber, IsVerified,
     PipelineStatus, SalesAgentID, ContactAttempts, LastContactAt, NextFollowUpAt, CreatedAt)
SELECT v.BusinessName, v.FirstName, v.LastName, v.Email, v.Phone, c.CityID, v.License, v.Verified,
       v.Pipeline, a.AgentID, v.Attempts, v.LastContact, v.NextFollowUp, v.CreatedAt
  FROM (VALUES
    (N'Apex Roofing Solutions',  N'James',  N'Wilson',  N'james.wilson@example.com',  '+1-214-555-0150', 'TX', N'Dallas',    N'TX-RC-10421',  1, 'ClosedWon',     N'grace.kim@example.com',   4, '2026-10-14T15:00:00', NULL,                  '2026-10-01T14:00:00'),
    (N'BlueWave Plumbing',       N'Robert', N'Miller',  N'robert.miller@example.com', '+1-305-555-0151', 'FL', N'Miami',     N'FL-CFC-20877', 1, 'Trial',         N'diego.ortiz@example.com', 3, '2026-11-30T16:00:00', '2026-12-28T15:00:00', '2026-10-05T14:00:00'),
    (N'Desert Comfort HVAC',     N'Thomas', N'Reed',    N'thomas.reed@example.com',   '+1-602-555-0152', 'AZ', N'Phoenix',   N'AZ-ROC-33190', 1, 'ClosedWon',     N'grace.kim@example.com',   5, '2026-10-20T18:00:00', NULL,                  '2026-10-03T14:00:00'),
    (N'Prime Electrical Group',  N'Andrew', N'Scott',   N'andrew.scott@example.com',  '+1-404-555-0153', 'GA', N'Atlanta',   NULL,            0, 'Contacted',     N'diego.ortiz@example.com', 2, '2026-12-10T15:30:00', '2026-12-21T14:00:00', '2026-11-20T14:00:00'),
    (N'Lone Star Roof Pros',     N'Carlos', N'Vega',    N'carlos.vega@example.com',   '+1-713-555-0154', 'TX', N'Houston',   N'TX-RC-11873',  1, 'ClosedWon',     N'grace.kim@example.com',   3, '2026-10-25T16:00:00', NULL,                  '2026-10-08T14:00:00'),
    (N'Sunshine Roofing Co',     N'Megan',  N'Price',   N'megan.price@example.com',   '+1-813-555-0155', 'FL', N'Tampa',     N'FL-CCC-30112', 1, 'ClosedWon',     N'diego.ortiz@example.com', 4, '2026-10-28T17:00:00', NULL,                  '2026-10-10T14:00:00'),
    (N'Peach State Comfort',     N'Kevin',  N'Hughes',  N'kevin.hughes@example.com',  '+1-404-555-0156', 'GA', N'Atlanta',   N'GA-CN-21455',  1, 'ClosedWon',     N'diego.ortiz@example.com', 3, '2026-11-15T15:00:00', NULL,                  '2026-10-12T14:00:00'),
    (N'Hill Country Remodeling', N'Rachel', N'Morgan',  N'rachel.morgan@example.com', '+1-512-555-0157', 'TX', N'Austin',    NULL,            1, 'ClosedWon',     N'grace.kim@example.com',   2, '2026-11-02T19:00:00', NULL,                  '2026-10-15T14:00:00'),
    (N'Gulf Coast Plumbing',     N'Luis',   N'Navarro', N'luis.navarro@example.com',  '+1-713-555-0158', 'TX', N'Houston',   N'TX-MPL-40981', 1, 'ClosedWon',     N'grace.kim@example.com',   6, '2026-11-21T16:30:00', NULL,                  '2026-10-18T14:00:00'),
    (N'Carolina Home Services',  N'Brian',  N'Cooper',  N'brian.cooper@example.com',  '+1-704-555-0159', 'NC', N'Charlotte', NULL,            0, 'Negotiation',   N'diego.ortiz@example.com', 5, '2026-12-11T18:00:00', '2026-12-19T15:00:00', '2026-11-01T14:00:00'),
    (N'Sonoran Pipes & Drains',  N'Nina',   N'Flores',  N'nina.flores@example.com',   '+1-520-555-0160', 'AZ', N'Tucson',    NULL,            0, 'VoicemailLeft', N'grace.kim@example.com',   2, '2026-12-08T17:00:00', '2026-12-18T16:00:00', '2026-11-25T14:00:00'),
    (N'Magic City Painters',     N'Oscar',  N'Diaz',    N'oscar.diaz@example.com',    '+1-305-555-0161', 'FL', N'Miami',     NULL,            0, 'ClosedLost',    N'diego.ortiz@example.com', 6, '2026-11-05T15:00:00', NULL,                  '2026-10-02T14:00:00')
  ) AS v (BusinessName, FirstName, LastName, Email, Phone, StateCode, CityName, License, Verified,
          Pipeline, SalesAgentEmail, Attempts, LastContact, NextFollowUp, CreatedAt)
  JOIN dbo.States s ON s.StateCode = v.StateCode
  JOIN dbo.Cities c ON c.StateID = s.StateID AND c.CityName = v.CityName
  JOIN dbo.Users  u ON u.Email = v.SalesAgentEmail
  JOIN dbo.Agents a ON a.UserID = u.UserID;
GO

-- Services each contractor offers
INSERT INTO dbo.ContractorServices (ContractorID, ServiceID)
SELECT ct.ContractorID, sv.ServiceID
  FROM (VALUES (N'Apex Roofing Solutions',  N'Roofing'),
               (N'BlueWave Plumbing',       N'Plumbing'),
               (N'Desert Comfort HVAC',     N'HVAC'),
               (N'Prime Electrical Group',  N'Electrical'),
               (N'Lone Star Roof Pros',     N'Roofing'),
               (N'Sunshine Roofing Co',     N'Roofing'),
               (N'Peach State Comfort',     N'HVAC'),
               (N'Peach State Comfort',     N'Electrical'),
               (N'Hill Country Remodeling', N'Remodeling'),
               (N'Hill Country Remodeling', N'Painting'),
               (N'Gulf Coast Plumbing',     N'Plumbing'),
               (N'Carolina Home Services',  N'Electrical'),
               (N'Carolina Home Services',  N'HVAC'),
               (N'Carolina Home Services',  N'Plumbing'),
               (N'Sonoran Pipes & Drains',  N'Plumbing'),
               (N'Magic City Painters',     N'Painting')) AS v (BusinessName, ServiceName)
  JOIN dbo.Contractors ct ON ct.BusinessName = v.BusinessName
  JOIN dbo.Services    sv ON sv.ServiceName  = v.ServiceName;

-- Cities each contractor covers
INSERT INTO dbo.ContractorServiceAreas (ContractorID, CityID)
SELECT ct.ContractorID, c.CityID
  FROM (VALUES (N'Apex Roofing Solutions',  'TX', N'Dallas'),
               (N'Apex Roofing Solutions',  'TX', N'Houston'),
               (N'Apex Roofing Solutions',  'TX', N'Austin'),
               (N'BlueWave Plumbing',       'FL', N'Miami'),
               (N'BlueWave Plumbing',       'FL', N'Orlando'),
               (N'BlueWave Plumbing',       'FL', N'Tampa'),
               (N'Desert Comfort HVAC',     'AZ', N'Phoenix'),
               (N'Desert Comfort HVAC',     'AZ', N'Tucson'),
               (N'Prime Electrical Group',  'GA', N'Atlanta'),
               (N'Prime Electrical Group',  'GA', N'Savannah'),
               (N'Lone Star Roof Pros',     'TX', N'Houston'),
               (N'Lone Star Roof Pros',     'TX', N'Dallas'),
               (N'Sunshine Roofing Co',     'FL', N'Tampa'),
               (N'Sunshine Roofing Co',     'FL', N'Orlando'),
               (N'Sunshine Roofing Co',     'FL', N'Miami'),
               (N'Peach State Comfort',     'GA', N'Atlanta'),
               (N'Peach State Comfort',     'GA', N'Savannah'),
               (N'Hill Country Remodeling', 'TX', N'Austin'),
               (N'Hill Country Remodeling', 'TX', N'Dallas'),
               (N'Gulf Coast Plumbing',     'TX', N'Houston'),
               (N'Gulf Coast Plumbing',     'TX', N'Dallas'),
               (N'Carolina Home Services',  'NC', N'Charlotte'),
               (N'Carolina Home Services',  'NC', N'Raleigh'),
               (N'Sonoran Pipes & Drains',  'AZ', N'Tucson'),
               (N'Sonoran Pipes & Drains',  'AZ', N'Phoenix'),
               (N'Magic City Painters',     'FL', N'Miami')) AS v (BusinessName, StateCode, CityName)
  JOIN dbo.Contractors ct ON ct.BusinessName = v.BusinessName
  JOIN dbo.States      s  ON s.StateCode = v.StateCode
  JOIN dbo.Cities      c  ON c.StateID = s.StateID AND c.CityName = v.CityName;
GO

/* ---------------------------------------------------------------------
   5. Subscriptions (includes a trial, a past-due and a cancelled one)
   --------------------------------------------------------------------- */
INSERT INTO dbo.ContractorSubscriptions (ContractorID, PlanID, Status, StartDate, RenewalDate, CancelledAt, CreatedAt)
SELECT ct.ContractorID, p.PlanID, v.Status, v.StartDate, v.RenewalDate, v.CancelledAt, v.StartDate
  FROM (VALUES (N'Apex Roofing Solutions',  N'Growth',       'Active',    '2026-10-15', '2027-01-15', NULL),
               (N'BlueWave Plumbing',       N'Starter',      'Trial',     '2026-12-01', '2026-12-31', NULL),
               (N'Desert Comfort HVAC',     N'Professional', 'Active',    '2026-10-20', '2027-01-20', NULL),
               (N'Lone Star Roof Pros',     N'Starter',      'Active',    '2026-10-25', '2027-01-25', NULL),
               (N'Sunshine Roofing Co',     N'Growth',       'Active',    '2026-10-28', '2027-01-28', NULL),
               (N'Peach State Comfort',     N'Growth',       'Active',    '2026-11-15', '2027-01-15', NULL),
               (N'Hill Country Remodeling', N'Starter',      'PastDue',   '2026-11-02', '2026-12-02', NULL),
               (N'Magic City Painters',     N'Starter',      'Cancelled', '2026-10-02', '2026-11-02', '2026-10-30')
       ) AS v (BusinessName, PlanName, Status, StartDate, RenewalDate, CancelledAt)
  JOIN dbo.Contractors       ct ON ct.BusinessName = v.BusinessName
  JOIN dbo.SubscriptionPlans p  ON p.PlanName      = v.PlanName;
GO

/* ---------------------------------------------------------------------
   6. Lead assignments (distribution history)
      UsesSubscription = 1 -> covered by the contractor's open plan (price 0)
      UsesSubscription = 0 -> pay-per-lead at the service default price
   --------------------------------------------------------------------- */
INSERT INTO dbo.LeadAssignments
    (LeadID, ContractorID, SubscriptionID, IsExclusive, Price, Status, AssignedAt, RespondedAt)
SELECT l.LeadID, ct.ContractorID,
       CASE WHEN v.UsesSubscription = 1 THEN sub.SubscriptionID END,
       v.IsExclusive,
       CASE WHEN v.UsesSubscription = 1 THEN 0
            ELSE sv.DefaultLeadPrice * CASE WHEN v.IsExclusive = 1 THEN 2 ELSE 1 END END,
       v.Status, v.AssignedAt, v.RespondedAt
  FROM (VALUES
    ('2026-11-02T09:15:00', N'Apex Roofing Solutions',  1, 0, 'Accepted', '2026-11-03T10:00:00', '2026-11-03T12:30:00'),
    ('2026-11-02T09:15:00', N'Lone Star Roof Pros',     1, 0, 'Refunded', '2026-11-03T10:05:00', '2026-11-04T09:00:00'),
    ('2026-11-04T11:05:00', N'Desert Comfort HVAC',     1, 1, 'Accepted', '2026-11-04T13:00:00', '2026-11-04T13:20:00'),
    ('2026-11-09T13:30:00', N'Hill Country Remodeling', 1, 0, 'Accepted', '2026-11-10T09:00:00', '2026-11-10T15:00:00'),
    ('2026-11-12T15:10:00', N'Sunshine Roofing Co',     1, 0, 'Accepted', '2026-11-13T10:00:00', '2026-11-13T11:45:00'),
    ('2026-11-22T19:05:00', N'Gulf Coast Plumbing',     0, 0, 'Accepted', '2026-11-23T09:30:00', '2026-11-23T10:10:00'),
    ('2026-11-24T11:40:00', N'Apex Roofing Solutions',  1, 0, 'Accepted', '2026-11-25T09:00:00', '2026-11-25T09:40:00'),
    ('2026-11-24T11:40:00', N'Lone Star Roof Pros',     1, 0, 'Accepted', '2026-11-25T09:05:00', '2026-11-25T14:00:00'),
    ('2026-12-01T07:55:00', N'Peach State Comfort',     1, 0, 'Sent',     '2026-12-01T09:00:00', NULL)
  ) AS v (LeadCreatedAt, BusinessName, UsesSubscription, IsExclusive, Status, AssignedAt, RespondedAt)
  JOIN dbo.Leads       l  ON l.CreatedAt     = v.LeadCreatedAt
  JOIN dbo.Services    sv ON sv.ServiceID    = l.ServiceID
  JOIN dbo.Contractors ct ON ct.BusinessName = v.BusinessName
  LEFT JOIN dbo.ContractorSubscriptions sub
         ON sub.ContractorID = ct.ContractorID
        AND sub.Status IN ('Trial', 'Active', 'PastDue');
GO

/* ---------------------------------------------------------------------
   7. Lead activity history
   --------------------------------------------------------------------- */
-- a) creation event for every lead (system activity, AgentID NULL)
INSERT INTO dbo.LeadActivities (LeadID, AgentID, ActivityType, Notes, CreatedAt)
SELECT LeadID, NULL, 'StatusChange', CONCAT('Lead created from ', Source, '.'), CreatedAt
  FROM dbo.Leads;

-- b) agent work on specific leads
INSERT INTO dbo.LeadActivities (LeadID, AgentID, ActivityType, Outcome, Notes, FollowUpAt, CreatedAt)
SELECT l.LeadID, a.AgentID, v.ActivityType, v.Outcome, v.Notes, v.FollowUpAt, v.CreatedAt
  FROM (VALUES
    ('2026-11-02T09:15:00', N'marcus.lee@example.com',    'Call',  'Answered',      N'Confirmed hail damage; homeowner available weekdays after 9 am.', NULL,                  '2026-11-02T10:30:00'),
    ('2026-11-02T09:15:00', N'marcus.lee@example.com',    'StatusChange', 'Qualified', N'New -> Qualified',                                            NULL,                  '2026-11-02T10:35:00'),
    ('2026-11-03T14:40:00', N'sofia.ramirez@example.com', 'Call',  'Voicemail',     N'Left voicemail with callback number.',                           '2026-11-04T10:00:00', '2026-11-03T16:00:00'),
    ('2026-11-03T14:40:00', N'sofia.ramirez@example.com', 'Call',  'Qualified',     N'Homeowner confirmed request and budget.',                        NULL,                  '2026-11-04T10:15:00'),
    ('2026-11-07T10:00:00', N'marcus.lee@example.com',    'Call',  'NoAnswer',      N'No answer, no voicemail box.',                                   '2026-11-10T10:00:00', '2026-11-08T09:30:00'),
    ('2026-11-07T10:00:00', N'marcus.lee@example.com',    'Email', NULL,            N'Sent follow-up email asking for a good time to call.',          '2026-12-18T15:00:00', '2026-11-10T10:05:00'),
    ('2026-11-10T09:45:00', N'sofia.ramirez@example.com', 'Call',  'NotInterested', N'Only wanted DIY advice; not ready to hire.',                     NULL,                  '2026-11-11T09:00:00'),
    ('2026-11-18T17:25:00', N'ethan.walsh@example.com',   'SMS',   NULL,            N'Sent follow-up text message.',                                   '2026-12-20T16:00:00', '2026-11-19T14:00:00'),
    ('2026-11-28T09:00:00', N'ethan.walsh@example.com',   'Call',  'OptOut',        N'Homeowner asked not to be contacted again.',                     NULL,                  '2026-11-28T10:00:00'),
    ('2026-12-03T18:30:00', N'sofia.ramirez@example.com', 'Call',  'NoAnswer',      N'No answer; will retry in the evening.',                          '2026-12-18T22:00:00', '2026-12-04T15:00:00'),
    ('2026-12-07T06:20:00', N'sofia.ramirez@example.com', 'Call',  'Qualified',     N'Emergency confirmed; homeowner ready to hire today.',            NULL,                  '2026-12-07T07:00:00')
  ) AS v (LeadCreatedAt, AgentEmail, ActivityType, Outcome, Notes, FollowUpAt, CreatedAt)
  JOIN dbo.Leads  l ON l.CreatedAt = v.LeadCreatedAt
  JOIN dbo.Users  u ON u.Email     = v.AgentEmail
  JOIN dbo.Agents a ON a.UserID    = u.UserID;
GO

/* ---------------------------------------------------------------------
   8. Contractor sales activity history
   --------------------------------------------------------------------- */
INSERT INTO dbo.ContractorActivities (ContractorID, AgentID, ActivityType, Outcome, Notes, FollowUpAt, CreatedAt)
SELECT ct.ContractorID, a.AgentID, v.ActivityType, v.Outcome, v.Notes, v.FollowUpAt, v.CreatedAt
  FROM (VALUES
    (N'Apex Roofing Solutions', N'grace.kim@example.com',   'Call',    'Interested',        N'Interested in roofing leads in Dallas-Fort Worth.',          NULL,                  '2026-10-10T15:00:00'),
    (N'Apex Roofing Solutions', N'grace.kim@example.com',   'Meeting', 'Signed',            N'Signed the Growth plan.',                                    NULL,                  '2026-10-14T15:00:00'),
    (N'BlueWave Plumbing',      N'diego.ortiz@example.com', 'Call',    'Voicemail',         N'Left voicemail.',                                            '2026-11-28T15:00:00', '2026-11-25T15:00:00'),
    (N'BlueWave Plumbing',      N'diego.ortiz@example.com', 'Call',    'Interested',        N'Wants to test lead quality before paying.',                  NULL,                  '2026-11-28T15:30:00'),
    (N'BlueWave Plumbing',      N'diego.ortiz@example.com', 'Call',    'CallbackRequested', N'Started a 30-day trial on the Starter plan.',                '2026-12-28T15:00:00', '2026-11-30T16:00:00'),
    (N'Prime Electrical Group', N'diego.ortiz@example.com', 'Call',    'NoAnswer',          N'No answer.',                                                 '2026-12-10T15:00:00', '2026-12-05T14:00:00'),
    (N'Prime Electrical Group', N'diego.ortiz@example.com', 'Call',    'Interested',        N'Asked for pricing by email.',                                '2026-12-21T14:00:00', '2026-12-10T15:30:00'),
    (N'Gulf Coast Plumbing',    N'grace.kim@example.com',   'Call',    'Interested',        N'Prefers pay-per-lead, no monthly plan.',                     NULL,                  '2026-11-21T16:30:00'),
    (N'Carolina Home Services', N'diego.ortiz@example.com', 'Meeting', 'Interested',        N'Negotiating a bundle for three services.',                   '2026-12-19T15:00:00', '2026-12-11T18:00:00'),
    (N'Sonoran Pipes & Drains', N'grace.kim@example.com',   'Call',    'Voicemail',         N'Left voicemail.',                                            '2026-12-08T17:00:00', '2026-12-03T17:00:00'),
    (N'Sonoran Pipes & Drains', N'grace.kim@example.com',   'Call',    'Voicemail',         N'Second voicemail.',                                          '2026-12-18T16:00:00', '2026-12-08T17:00:00'),
    (N'Magic City Painters',    N'diego.ortiz@example.com', 'Call',    'NotInterested',     N'Cancelled: leads were outside their preferred neighborhoods.', NULL,                '2026-11-05T15:00:00')
  ) AS v (BusinessName, AgentEmail, ActivityType, Outcome, Notes, FollowUpAt, CreatedAt)
  JOIN dbo.Contractors ct ON ct.BusinessName = v.BusinessName
  JOIN dbo.Users       u  ON u.Email = v.AgentEmail
  JOIN dbo.Agents      a  ON a.UserID = u.UserID;
GO

PRINT 'Synthetic data loaded.';
GO
