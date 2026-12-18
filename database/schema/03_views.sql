/* =====================================================================
   Home Services Lead Management Platform
   File    : database/schema/03_views.sql
   Purpose : Read-only views used by the CRM dashboard and the API.
             A view saves a complex JOIN once so the backend can just
             SELECT from it.
   ===================================================================== */

USE Home_leads;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ---------------------------------------------------------------------
   vw_LeadDetails
   One row per lead with homeowner, service, location and agent info.
   Used by: agent work queue, lead detail page.
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_LeadDetails
AS
SELECT
    l.LeadID,
    l.LeadCode,
    l.Status,
    l.Urgency,
    l.Source,
    s.ServiceName,
    l.Description,
    h.HomeownerID,
    h.FirstName + N' ' + h.LastName       AS HomeownerName,
    h.Phone                               AS HomeownerPhone,
    h.Email                               AS HomeownerEmail,
    h.PreferredContactTime,
    h.DoNotContact,
    c.CityName,
    st.StateCode,
    l.ZipCode,
    l.AssignedAgentID,
    u.FirstName + N' ' + u.LastName       AS AssignedAgentName,
    ( SELECT COUNT(*)
        FROM dbo.LeadAssignments la
       WHERE la.LeadID = l.LeadID
         AND la.Status <> 'Refunded' )    AS ContractorsAssigned,
    l.ConsentVersion,
    l.ConsentAt,
    l.IsSynthetic,
    l.CreatedAt,
    l.UpdatedAt
FROM dbo.Leads            AS l
JOIN dbo.Homeowners       AS h  ON h.HomeownerID = l.HomeownerID
JOIN dbo.Services         AS s  ON s.ServiceID   = l.ServiceID
JOIN dbo.Cities           AS c  ON c.CityID      = l.CityID
JOIN dbo.States           AS st ON st.StateID    = c.StateID
LEFT JOIN dbo.Agents      AS a  ON a.AgentID     = l.AssignedAgentID
LEFT JOIN dbo.Users       AS u  ON u.UserID      = a.UserID;
GO

/* ---------------------------------------------------------------------
   vw_ContractorPipeline
   One row per contractor: sales status, services, areas, current plan.
   Used by: sales dashboard.
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_ContractorPipeline
AS
SELECT
    ct.ContractorID,
    ct.BusinessName,
    ct.ContactFirstName + N' ' + ct.ContactLastName AS ContactName,
    ct.Phone,
    ct.Email,
    c.CityName                                      AS HeadquartersCity,
    st.StateCode                                    AS HeadquartersState,
    ct.PipelineStatus,
    u.FirstName + N' ' + u.LastName                 AS SalesAgentName,
    ct.ContactAttempts,
    ct.LastContactAt,
    ct.NextFollowUpAt,
    ct.IsVerified,
    ( SELECT STRING_AGG(sv.ServiceName, N', ') WITHIN GROUP (ORDER BY sv.ServiceName)
        FROM dbo.ContractorServices cs
        JOIN dbo.Services sv ON sv.ServiceID = cs.ServiceID
       WHERE cs.ContractorID = ct.ContractorID )   AS Services,
    ( SELECT STRING_AGG(ci.CityName, N', ') WITHIN GROUP (ORDER BY ci.CityName)
        FROM dbo.ContractorServiceAreas sa
        JOIN dbo.Cities ci ON ci.CityID = sa.CityID
       WHERE sa.ContractorID = ct.ContractorID )   AS ServiceAreas,
    sub.PlanName                                    AS CurrentPlan,
    sub.Status                                      AS SubscriptionStatus,
    sub.RenewalDate
FROM dbo.Contractors AS ct
JOIN dbo.Cities      AS c  ON c.CityID   = ct.CityID
JOIN dbo.States      AS st ON st.StateID = c.StateID
LEFT JOIN dbo.Agents AS a  ON a.AgentID  = ct.SalesAgentID
LEFT JOIN dbo.Users  AS u  ON u.UserID   = a.UserID
OUTER APPLY
(   -- the contractor's open subscription, if any
    SELECT TOP (1) p.PlanName, cs.Status, cs.RenewalDate
      FROM dbo.ContractorSubscriptions cs
      JOIN dbo.SubscriptionPlans p ON p.PlanID = cs.PlanID
     WHERE cs.ContractorID = ct.ContractorID
       AND cs.Status IN ('Trial', 'Active', 'PastDue')
     ORDER BY cs.StartDate DESC
) AS sub;
GO

/* ---------------------------------------------------------------------
   vw_SubscriptionUsage
   Open subscriptions and how many leads each contractor received in the
   CURRENT calendar month vs. the plan limit.
   Used by: lead distribution (fairness + plan limits), account manager.
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_SubscriptionUsage
AS
SELECT
    cs.SubscriptionID,
    ct.ContractorID,
    ct.BusinessName,
    p.PlanName,
    cs.Status,
    p.MonthlyPrice,
    p.LeadsPerMonth,
    p.IncludesExclusiveLeads,
    ISNULL(u.LeadsThisMonth, 0)                     AS LeadsThisMonth,
    p.LeadsPerMonth - ISNULL(u.LeadsThisMonth, 0)   AS LeadsRemaining,
    cs.RenewalDate
FROM dbo.ContractorSubscriptions AS cs
JOIN dbo.Contractors             AS ct ON ct.ContractorID = cs.ContractorID
JOIN dbo.SubscriptionPlans       AS p  ON p.PlanID        = cs.PlanID
OUTER APPLY
(
    SELECT COUNT(*) AS LeadsThisMonth
      FROM dbo.LeadAssignments la
     WHERE la.SubscriptionID = cs.SubscriptionID
       AND la.Status <> 'Refunded'
       AND la.AssignedAt >= DATEFROMPARTS(YEAR(SYSUTCDATETIME()), MONTH(SYSUTCDATETIME()), 1)
) AS u
WHERE cs.Status IN ('Trial', 'Active', 'PastDue');
GO

/* ---------------------------------------------------------------------
   vw_ContractorRevenue
   Revenue per contractor = monthly plan fee (if subscribed)
                          + pay-per-lead purchases (not refunded).
   Used by: admin financial dashboard.
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_ContractorRevenue
AS
SELECT
    ct.ContractorID,
    ct.BusinessName,
    ISNULL(sub.MonthlyPrice, 0)                         AS MonthlySubscriptionFee,
    ISNULL(ppl.PayPerLeadCount, 0)                      AS PayPerLeadCount,
    ISNULL(ppl.PayPerLeadTotal, 0)                      AS PayPerLeadTotal,
    ISNULL(sub.MonthlyPrice, 0) + ISNULL(ppl.PayPerLeadTotal, 0) AS TotalRevenue
FROM dbo.Contractors AS ct
OUTER APPLY
(
    SELECT TOP (1) p.MonthlyPrice
      FROM dbo.ContractorSubscriptions cs
      JOIN dbo.SubscriptionPlans p ON p.PlanID = cs.PlanID
     WHERE cs.ContractorID = ct.ContractorID
       AND cs.Status IN ('Active', 'PastDue')        -- trials are free
     ORDER BY cs.StartDate DESC
) AS sub
OUTER APPLY
(
    SELECT COUNT(*) AS PayPerLeadCount, SUM(la.Price) AS PayPerLeadTotal
      FROM dbo.LeadAssignments la
     WHERE la.ContractorID   = ct.ContractorID
       AND la.SubscriptionID IS NULL
       AND la.Status IN ('Sent', 'Accepted')
) AS ppl;
GO

PRINT 'Views created.';
GO
