/* =====================================================================
   Home Services Lead Management Platform
   File    : database/run_all.sql
   Purpose : Build the whole development database in one click.

   HOW TO RUN (SSMS 22)
     1. Open this file in SSMS (File > Open > File...).
     2. Turn on SQLCMD mode: menu Query > SQLCMD Mode.
     3. Change RepoPath below if your repository is in another folder.
     4. Press F5 (Execute).

   It drops and recreates Home_leads, so it is safe to re-run
   any time you want a clean demo environment.
   ===================================================================== */

:setvar RepoPath "C:\Users\julia\Documents\home-services-lead-platform"
:on error exit

:r "$(RepoPath)\database\00_create_database.sql"
:r "$(RepoPath)\database\schema\01_tables.sql"
:r "$(RepoPath)\database\schema\02_indexes.sql"
:r "$(RepoPath)\database\schema\03_views.sql"
:r "$(RepoPath)\database\schema\04_stored_procedures.sql"
:r "$(RepoPath)\database\seeds\001_reference_data.sql"
:r "$(RepoPath)\database\seeds\002_synthetic_data.sql"

PRINT '=== Home_leads is ready. Next: run database\tests\verify_database.sql ===';
GO
