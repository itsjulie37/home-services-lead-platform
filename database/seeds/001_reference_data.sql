/* =====================================================================
   Home Services Lead Management Platform
   File    : database/seeds/001_reference_data.sql
   Purpose : Lookup data: states, cities, services and plans.
   Note    : Prices are DEVELOPMENT ASSUMPTIONS, not validated market
             prices.
   ===================================================================== */

USE Home_leads;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;   -- required by filtered / computed-column indexes
GO

INSERT INTO dbo.States (StateCode, StateName)
VALUES ('TX', N'Texas'),
       ('FL', N'Florida'),
       ('AZ', N'Arizona'),
       ('GA', N'Georgia'),
       ('NC', N'North Carolina');

-- Cities are inserted by joining on StateCode, so we never hard-code IDs.
INSERT INTO dbo.Cities (StateID, CityName)
SELECT s.StateID, v.CityName
  FROM (VALUES ('TX', N'Dallas'),    ('TX', N'Houston'), ('TX', N'Austin'),
               ('FL', N'Miami'),     ('FL', N'Orlando'), ('FL', N'Tampa'),
               ('AZ', N'Phoenix'),   ('AZ', N'Tucson'),
               ('GA', N'Atlanta'),   ('GA', N'Savannah'),
               ('NC', N'Charlotte'), ('NC', N'Raleigh')) AS v (StateCode, CityName)
  JOIN dbo.States s ON s.StateCode = v.StateCode;

INSERT INTO dbo.Services (ServiceName, Description, DefaultLeadPrice)
VALUES (N'Roofing',    N'Roof repair, replacement, inspections and gutters.', 65.00),
       (N'HVAC',       N'Heating, ventilation and air-conditioning repair and installation.', 55.00),
       (N'Remodeling', N'Kitchen, bathroom and interior remodeling projects.', 60.00),
       (N'Electrical', N'Panels, wiring, lighting and electrical repairs.', 45.00),
       (N'Plumbing',   N'Leaks, drains, water heaters and pipe repairs.', 40.00),
       (N'Painting',   N'Interior and exterior painting.', 30.00);

INSERT INTO dbo.SubscriptionPlans (PlanName, MonthlyPrice, LeadsPerMonth, IncludesExclusiveLeads)
VALUES (N'Starter',      99.00,  5, 0),
       (N'Growth',      199.00, 12, 0),
       (N'Professional', 349.00, 25, 1);
GO

PRINT 'Reference data loaded.';
GO
