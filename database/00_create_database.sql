/* =====================================================================
   Home Services Lead Management Platform
   File    : database/00_create_database.sql
   Purpose : (Re)create the development database Home_leads.
   Engine  : SQL Server 2025 Express (compatible with 2019+)

   WARNING : DEVELOPMENT ONLY. This script DROPS the database if it
             already exists. Never run it against a production server.
   ===================================================================== */

USE master;
GO

IF DB_ID(N'Home_leads') IS NOT NULL
BEGIN
    PRINT 'Dropping existing Home_leads database (development rebuild)...';
    ALTER DATABASE Home_leads SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE Home_leads;
END
GO

CREATE DATABASE Home_leads;
GO

-- Simple recovery is enough for a local development database.
ALTER DATABASE Home_leads SET RECOVERY SIMPLE;
GO

PRINT 'Home_leads created.';
GO
