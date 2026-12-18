/* =====================================================================
   Home Services Lead Management Platform
   File    : database/queries/portfolio_queries.sql
   Purpose : Business questions answered with SQL. These are the same
             questions the admin dashboard will answer in Phase 5.
             Run each block on its own (select it + F5 in SSMS).
   ===================================================================== */

USE Home_leads;
GO

-- Q1. Lead funnel: how many leads are in each status?
SELECT Status, COUNT(*) AS Leads,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS PctOfTotal
  FROM dbo.Leads
 GROUP BY Status
 ORDER BY Leads DESC;

-- Q2. Demand map: leads by state and service (where should we advertise?)
SELECT st.StateCode, s.ServiceName, COUNT(*) AS Leads
  FROM dbo.Leads l
  JOIN dbo.Services s ON s.ServiceID = l.ServiceID
  JOIN dbo.Cities   c ON c.CityID    = l.CityID
  JOIN dbo.States  st ON st.StateID  = c.StateID
 GROUP BY st.StateCode, s.ServiceName
 ORDER BY st.StateCode, Leads DESC;

-- Q3. Agent workload: open leads per lead agent vs. capacity
SELECT u.FirstName + N' ' + u.LastName AS Agent,
       SUM(CASE WHEN l.Status IN ('New', 'Contacting', 'Qualified') THEN 1 ELSE 0 END) AS OpenLeads,
       a.MaxActiveLeads,
       COUNT(l.LeadID) AS TotalLeadsHandled
  FROM dbo.Agents a
  JOIN dbo.Users  u ON u.UserID = a.UserID
  LEFT JOIN dbo.Leads l ON l.AssignedAgentID = a.AgentID
 WHERE u.Role = 'LeadAgent'
 GROUP BY u.FirstName, u.LastName, a.MaxActiveLeads
 ORDER BY OpenLeads DESC;

-- Q4. Lead source performance: which channel produces qualified leads?
SELECT Source,
       COUNT(*) AS Leads,
       SUM(CASE WHEN Status IN ('Qualified', 'Assigned', 'Closed') THEN 1 ELSE 0 END) AS QualifiedOrBetter,
       CAST(100.0 * SUM(CASE WHEN Status IN ('Qualified', 'Assigned', 'Closed') THEN 1 ELSE 0 END)
            / COUNT(*) AS DECIMAL(5,1)) AS QualificationRatePct
  FROM dbo.Leads
 GROUP BY Source
 ORDER BY QualificationRatePct DESC;

-- Q5. Returning homeowners (one person, several requests)
SELECT h.FirstName + N' ' + h.LastName AS Homeowner, COUNT(*) AS Requests,
       STRING_AGG(s.ServiceName, N', ') AS Services
  FROM dbo.Homeowners h
  JOIN dbo.Leads    l ON l.HomeownerID = h.HomeownerID
  JOIN dbo.Services s ON s.ServiceID   = l.ServiceID
 GROUP BY h.HomeownerID, h.FirstName, h.LastName
HAVING COUNT(*) > 1;

-- Q6. Contractor sales pipeline (sales dashboard)
SELECT PipelineStatus, COUNT(*) AS Contractors
  FROM dbo.Contractors
 GROUP BY PipelineStatus
 ORDER BY Contractors DESC;

-- Q7. Follow-ups due in the next 7 days (contractors + leads)
SELECT 'Contractor' AS Type, BusinessName AS Name, NextFollowUpAt AS DueAt
  FROM dbo.Contractors
 WHERE NextFollowUpAt BETWEEN SYSUTCDATETIME() AND DATEADD(DAY, 7, SYSUTCDATETIME())
UNION ALL
SELECT 'Lead', l.LeadCode, la.FollowUpAt
  FROM dbo.LeadActivities la
  JOIN dbo.Leads l ON l.LeadID = la.LeadID
 WHERE la.FollowUpAt BETWEEN SYSUTCDATETIME() AND DATEADD(DAY, 7, SYSUTCDATETIME())
 ORDER BY DueAt;

-- Q8. Qualified leads waiting for a contractor + how many contractors could take them
SELECT d.LeadCode, d.ServiceName, d.CityName, d.StateCode, d.Urgency,
       ( SELECT COUNT(*)
           FROM dbo.Contractors ct
           JOIN dbo.ContractorServices     cs ON cs.ContractorID = ct.ContractorID
           JOIN dbo.ContractorServiceAreas sa ON sa.ContractorID = ct.ContractorID
           JOIN dbo.Leads l ON l.LeadID = d.LeadID
          WHERE cs.ServiceID = l.ServiceID
            AND sa.CityID    = l.CityID
            AND ct.PipelineStatus IN ('Trial', 'ClosedWon') ) AS EligibleCustomers
  FROM dbo.vw_LeadDetails d
 WHERE d.Status = 'Qualified'
 ORDER BY EligibleCustomers, d.Urgency;   -- 0 = market gap: we need contractors there

-- Q9. Revenue snapshot
SELECT BusinessName, MonthlySubscriptionFee, PayPerLeadCount, PayPerLeadTotal, TotalRevenue
  FROM dbo.vw_ContractorRevenue
 WHERE TotalRevenue > 0
 ORDER BY TotalRevenue DESC;

-- Q10. Plan usage this month (who is close to their limit?)
SELECT BusinessName, PlanName, Status, LeadsThisMonth, LeadsPerMonth, LeadsRemaining
  FROM dbo.vw_SubscriptionUsage
 ORDER BY LeadsRemaining;
