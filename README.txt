Lynnaya Oudom Resort PMS — PWA package

Deployment:
1. Upload all files in this folder to the SAME folder on an HTTPS website.
2. Open the deployed index.html once while online.
3. On Android Chrome, use the browser menu > Install app (or Add to Home screen).
4. Launch the installed app once online so the app shell and libraries can be cached.

Important:
- Do not open index.html directly as a file:// URL. Service workers require HTTPS
  (localhost is allowed for testing).
- The PWA shell can reopen offline after it has been loaded online at least once.
- Internet-dependent functions (Telegram sending, cloud/API requests, remote services)
  still require an internet connection.
- Keep index.html, manifest.webmanifest, sw.js, and both icon files together.

Icon update:
- The PWA launcher icons now use the blue logo image supplied by the user.
- If an already-installed app still shows its old icon, remove it from the home screen and install it again after the website updates.

News Feed PDF attachment update:
- The News Feed composer now accepts one PDF attachment (maximum 25 MB).
- Uploaded PDFs are saved in the existing private Supabase Storage bucket `pdf-files`.
- Each upload is registered in `public.pdf_documents`, so it appears in both
  “Choose Real Name PDF / Image” and “Choose Reservation Listing PDF” Supabase pickers.
- The News Feed post displays a View PDF action for its attachment.
- Run SUPABASE-SETUP.sql in Supabase SQL Editor before deploying this update.
- The SQL policies in this sample are demo-only anonymous policies. Restrict them
  to authenticated staff and role-based access before production deployment.

News Feed automatic Reservation Listing import:
- When a PDF is attached to a News Feed post, the app now checks it with the existing Reservation Listing PDF parser.
- If reservation rows are recognized, they are imported immediately after the post is published. No confirmation dialog or success alert is shown.
- The import summary appears in the News Feed status message and PDF import status.
- If the attachment is not a supported Reservation Listing, it is still posted and stored, but no reservations are changed.


News Feed PDF deletion update (v40):
- Each News Feed PDF attachment now has a "Delete PDF" button next to "View PDF".
- The action asks for confirmation, removes the file from the private `pdf-files` Storage bucket, deletes its `pdf_documents` library record, and clears the attachment fields from the News Feed post.
- The text post remains in the feed.
- Run the updated NEWS-FEED-SUPABASE-SQL.sql (or SUPABASE-SETUP.sql for a fresh setup) to add the News Feed attachment-update policy required by this action.
- The included anonymous policies are demo-only; restrict them to authenticated staff and role-based access before production use.


News Feed PDF upload fix (v46):
- Re-run NEWS-FEED-SUPABASE-SQL.sql in Supabase SQL Editor before deploying.
- This migration ensures the private pdf-files bucket is configured for PDF files up to 25 MB, and creates the required Storage upload/read and pdf_documents insert/read RLS policies for anon and authenticated roles.
- The file picker accepts Android providers that report application/octet-stream for a .pdf file; the uploaded object is still stored with application/pdf content type.
- If upload still fails, the News Feed status now displays Supabase error code/details/hint to help identify project-specific configuration issues.
- The included anon policies are demo-only and allow anyone with access to the app to upload/read shared PDFs. Restrict to authenticated staff before public production deployment.


VERSION 49 — IMPORT BOTH NEWEST SUPABASE PDF REPORT TYPES
- On startup, import the newest Arrivals Listing (Simple) PDF and the newest
  Arrivals, Stayovers and Departures PDF independently from Supabase.
- The Simple Listing parser is selected only when the PDF contains the
  "Arrivals Listing (Simple)" report heading.
- The RoomMaster daily-report parser is selected only when the PDF contains
  the "Arrivals, Stayovers and Departures" heading and its Arrivals/Stayovers
  section headers.
- Each type is searched newest-first independently; a newer upload of one
  type cannot prevent the newest upload of the other type from importing.
- If one type is missing or fails, the other type still runs independently.
- No reservation records are deleted by this update; existing import
  reconciliation behavior is retained.
- Deploy the ZIP contents to Netlify. No new SQL migration is required.


VERSION 50 — NEWS FEED PDF DELETE PERMISSIONS
- Diagnosed v49: DELETE grants existed, but RLS DELETE policies were missing
  from the v46 SQL migration for pdf_documents, storage.objects, and
  pms_news_posts.
- Added idempotent v50 DELETE policies for all three resources to both SQL
  setup scripts.
- Improved News Feed delete error details and migration guidance.
INSTALL:
1. Run NEWS-FEED-SUPABASE-SQL.sql (or SUPABASE-SETUP.sql) in Supabase SQL Editor.
2. Deploy the v50 ZIP contents to Netlify.
3. Refresh/reopen the PMS and retry Delete PDF.
NOTE: The SQL policies permit anon/authenticated deletes for this shared/demo
configuration. For production, restrict these policies to authorized staff.


VERSION 51 — FIX PARTIAL PDF DELETION / STALE NEWS FEED CARDS
- Video review showed the Storage object could become unavailable while the
  News Feed post remained visible ("Object not found" when opening the PDF).
- Delete now removes every News Feed post linked to the selected storage_path,
  removes the pdf_documents metadata row, then removes the Storage object.
- Already-missing Storage objects are treated as successfully cleaned up.
- Local feed state is filtered by storage_path and the feed is reloaded.
- No guest or reservation data is changed.
INSTALL:
1. Run the v50/v51 DELETE policies in NEWS-FEED-SUPABASE-SQL.sql in Supabase.
2. Deploy all v51 files to Netlify.
3. Refresh/reopen News Feed. Delete a stale PDF card again if it remains.


VERSION 52 - NEWS FEED DELETE VERIFICATION
The PDF delete action now requests deleted row IDs and verifies that the exact News Feed post is absent after refresh. This prevents a false success message when Supabase RLS silently blocks a DELETE. If the action reports a permission/RLS error, run NEWS-FEED-SUPABASE-SQL.sql in the Supabase SQL Editor and reload the app.


VERSION 54 FIXES
- Removed PSUR from the active room inventory. Imported rows assigned to PSUR
  are not added to the Room Matrix, and legacy PSUR room keys are filtered out.
- News Feed now caches successfully published posts on this device and merges
  them with Supabase results so a temporary empty/incomplete SELECT result
  does not make the just-published post disappear.
- News Feed SQL now grants SELECT and INSERT policies to both anon and
  authenticated app roles.
IMPORTANT: Run the updated NEWS-FEED-SUPABASE-SQL.sql in Supabase SQL Editor,
then redeploy this ZIP to Netlify. The local cache is a device fallback; the
Supabase policy is required for shared posts to sync across devices.


VERSION 55 — RESTORE PSUR IN MATRIX TABLE AND SUPABASE
- Added PSUR (Presidential Suite) to the official room inventory so it appears in the Matrix Table and room selectors.
- Existing installations automatically add PSUR without removing their other configured official rooms.
- Supabase reservation loading/saving now retains the PSUR room key through the existing pms_reservation_store JSONB snapshot.
- The SQL migration preserves existing reservations and migrates the legacy `Presidential Suites` key to `PSUR` when needed.
INSTALL:
1. Run the updated NEWS-FEED-SUPABASE-SQL.sql in Supabase SQL Editor (or SUPABASE-SETUP.sql for a fresh setup).
2. Deploy all ZIP contents to Netlify, replacing the existing v54 files.
3. Reload the PMS while online. PSUR will appear in the Matrix Table.


VERSION 56 — PSUR IMPORT FIX FOR BOTH ROOMMASTER PDF LAYOUTS
- The daily Arrivals / Stayovers / Departures parser now recognizes PSUR as a room identifier, alongside numbered rooms.
- Added support for the current RoomMaster daily-report column order, where the confirmation number follows the room, adults, children, and group columns.
- The reservation and Real Name import workflows now share the same daily-report parsing result, including PSUR and confirmation number.
- The Arrivals Listing (Simple) parser continues to import its own reservation rows, including PSUR, without changing its existing reconciliation behavior.
- Existing v55 Supabase SQL already includes PSUR in the reservation JSONB migration; no additional SQL migration is required for this parser fix.
INSTALL:
1. Deploy all ZIP contents to Netlify, replacing the existing files.
2. The service-worker cache has been advanced so devices fetch the updated app.
3. Reload the PMS while online, then import the latest PDFs using their respective import tools.
4. Confirm that the PSUR booking appears in the Matrix Table for its check-in/check-out dates.


VERSION 57 — AUTO-IMPORT THE LATEST TWO SUPABASE REPORTS
- On PMS startup, Supabase auto-import now searches the PDF library once and imports the newest Arrivals Listing (Simple) PDF plus the newest Arrivals, Stayovers and Departures PDF.
- It imports one latest file per report type only; older uploads of either type are not imported.
- The newest matching file is selected by Supabase created_at order, even if its parsed row count is zero; the importer will not silently fall back to an older upload.
- Manual single-report import buttons remain available.
INSTALL:
1. Deploy all ZIP contents to Netlify, replacing the existing files.
2. The service-worker cache has been advanced so devices fetch the updated app.
3. Reload the PMS while online. On startup it will import the newest two report types from Supabase.


VERSION 58 — AUTOMATIC CLEANUP OF OLDER SUPABASE REPORT UPLOADS
- When a new Arrivals Listing (Simple) PDF is uploaded through News Feed, the PMS identifies its report type and deletes older matching Reservation Listing PDFs from Supabase Storage and the pdf_documents library.
- When a new Arrivals, Stayovers and Departures PDF is uploaded, it similarly deletes older matching daily-report PDFs.
- The newest Reservation Listing and newest daily report are retained independently, so uploading one type does not delete the latest file of the other type.
- Associated News Feed entries linked to deleted older report files are also removed to avoid stale attachments.
- Unrecognized PDFs are left untouched. If Supabase permissions prevent cleanup, the new upload remains saved and the status reports the cleanup issue.
INSTALL:
1. Deploy all ZIP contents to Netlify, replacing the existing files.
2. No new SQL migration is required if the existing pdf_documents DELETE and pdf-files Storage DELETE policies from the previous setup are already enabled.
3. Reload the PMS while online. Future report uploads through the PMS News Feed will automatically replace older uploads of the same report type.


VERSION 59 — PSUR SINGLE-ROOM RESERVATION FIX
- PSUR is treated as one physical room, like every other room in the Availability Matrix.
- During Real Name PDF import, overlapping PSUR rows in the same import are detected; only the first eligible reservation is retained and subsequent overlapping rows are skipped with an explanation.
- A final import-time safeguard prevents a second overlapping PSUR reservation from being created while processing multiple rows.
- Non-overlapping PSUR stays remain allowed. Other rooms and their reservation behavior are unchanged.
INSTALL:
1. Deploy all ZIP contents to Netlify, replacing the existing files.
2. The service-worker cache has been advanced to v50. Reload the PMS while online.
3. Test PSUR in Availability and import preview before using the data operationally.


VERSION 60 — PSUR SINGLE-ROOM OVERLAP PROTECTION
- The Reservation Listing edited-text import now rejects a new PSUR stay if it overlaps an active PSUR booking.
- The Availability Matrix shows at most one active PSUR reservation per date, protecting the display from legacy overlapping records already stored in the PMS.
- Existing reservation records are not deleted; the display chooses an in-house booking first, then a real guest, then the earliest check-in.
- Check-out remains exclusive, so a new PSUR guest may check in on the same date the previous guest checks out.
- Other room import and display behavior is unchanged.
- Service worker cache bumped to v51.


VERSION 62 UPDATE — SUPABASE LOADING PROGRESS + R18 ROOM RATE
- Availability Matrix now displays a blocking Supabase import dialog with a percentage progress bar while the latest Reservation Listing and Daily Arrivals/Stayovers PDFs are being checked and applied.
- The loading dialog remains visible until the automatic Real Name / room-assignment application completes, preventing users from mistaking partially loaded room assignments for final results.
- Reservation Listing (R18 / Arrivals Listing Simple) room rates parsed from reservation notes are now also applied when the imported reservation matches an existing booking by confirmation and stay dates, including the authoritative in-house room match.
- Existing booking total amounts and folios are preserved when only the reservation-note room rate is updated.
- Service-worker cache version bumped to v53.


VERSION 63 — ROOMMASTER-INSPIRED UI REFRESH
- Updated the overall PMS visual theme with a modern hotel-operations palette, refined navigation, cleaner cards, tables, forms, and mobile spacing.
- Kept the existing reservation, room matrix, Supabase PDF import, room-rate, POS, and reporting workflows intact; this release is a presentation-layer refresh.
- Updated PWA service-worker cache to v54 so deployed browsers can fetch the refreshed interface.


============================================================
V64 — SUPABASE STAFF LOGIN (PRE-DEPLOYMENT SETUP REQUIRED)
============================================================

This version replaces the old device-local username/password login with
Supabase Auth email/password login. Existing v63 remains your backup.

ADMIN EMAIL: meunoudom9@gmail.com

BEFORE deploying v64:
1. Back up the Supabase project/database.
2. In Supabase Dashboard > Authentication > Users, create/invite the
   Administrator user meunoudom9@gmail.com. Set the password privately
   in Supabase; never share it in chat. Confirm the email if required.
3. Open SQL Editor and run SUPABASE-V64-SECURE-AUTH-RLS.sql.
4. Confirm the Admin profile exists in public.pms_staff_profiles.
5. Deploy v64 only after these steps; then test sign-in and reservation/PDF
   sync using a test staff account before using it for live operations.

The SQL migration removes legacy anonymous policies from the reservation,
News Feed and PDF metadata tables and applies authenticated staff policies.
Other PMS modules still have local-device storage in this v64 stage; the
broader shared hotel data migration is a separate next stage.

Do not publish a Supabase service_role key in this website. The existing
browser publishable key is not a substitute for RLS.

VERSION 65 — PER-HOTEL SUPABASE CONNECTION SETTINGS (INITIAL CONFIGURATION RELEASE)
- Added a Hotel Database Configuration panel to the staff login screen.
- The panel requires the currently connected project's active Main Admin profile
  (role='main_admin') before it can save a different Supabase URL/key.
- Added URL validation, a Supabase Auth health-endpoint connection check, automatic
  Project ID detection, and local-device configuration storage.
- Both Supabase Auth and the reservation/PDF integration now read the same selected
  project configuration. The original Lynnaya project remains the default when no
  custom configuration has been saved.
- Only a browser-safe publishable/anon key is accepted. Never enter a service_role
  or secret key.
- Added SUPABASE-MAIN-ADMIN-ROLE-MIGRATION.sql to promote the existing intended
  Lynnaya Main Admin (oudommeun9@gmail.com) while retaining meunoudom168@gmail.com
  as Admin. The migration is not run automatically.
- Added SUPABASE-NEW-HOTEL-MAIN-ADMIN-TEMPLATE.sql as a role-bootstrap template for
  a new hotel project after its PMS schema/auth tables are installed.
- Service worker cache advanced to v56.

IMPORTANT LIMITATIONS / DEPLOYMENT NOTES FOR v65
1. Run SUPABASE-MAIN-ADMIN-ROLE-MIGRATION.sql in the existing Lynnaya Supabase
   project before using the database-change panel. Confirm the Main Admin email
   first. Do not run the new-hotel template against the live Lynnaya project.
2. Connection settings are stored in this browser/device only. Repeat the setup
   on each device/browser that uses that hotel's website.
3. This release does not automatically create Netlify sites, Supabase projects,
   hotel schemas, Auth users, or DNS/custom domains. Each hotel still needs its
   own separately deployed website and separately provisioned Supabase project.
4. Use a dedicated website origin for each hotel. Do not switch one live hotel's
   website between hotels: browser-local PMS settings/data are not yet partitioned
   by tenant, and local records may remain on that browser after changing projects.
5. The connection test confirms the Supabase Auth endpoint is reachable with the
   supplied public key. It does not prove that every PMS table, Storage bucket,
   RLS policy, or PDF import workflow has been installed. Install and test the
   complete hotel schema before staff use the new project.
6. The existing v64 SQL scripts include older setup history. Do not blindly run
   SUPABASE-SETUP.sql on a production tenant; it contains demo/anon policies.
   Review and install the authenticated v64 schema/policies for the target project.
7. No live Supabase project or Netlify deployment was changed by building this ZIP.


VERSION 66 — PER-HOTEL SUPABASE DATABASE CONNECTION
- Lynnaya's existing Supabase project remains the built-in default.
- Hotel Database Configuration on the login screen can connect this browser
  to another hotel's Supabase project using its Project URL and browser-safe
  publishable/anon key.
- Before switching, V66 signs in to the TARGET project using the target hotel's
  own Main Admin credentials and verifies that the authenticated user has an
  active pms_staff_profiles record with role = 'main_admin' and matching email.
- Target credentials are not stored. The connection URL/key are saved locally
  in this device/browser only. Configure each device separately.
- "Use Lynnaya Default Project" clears the local override and reconnects to
  Lynnaya's built-in Supabase project.
- Role labels remain distinct: main_admin = Main Admin, admin = Admin,
  staff = Staff. Existing login and hotel workflows are otherwise unchanged.
- For a new hotel, follow V66-HOTEL-DATABASE-SETUP-GUIDE.txt and run the
  secure-auth SQL plus SUPABASE-NEW-HOTEL-MAIN-ADMIN-TEMPLATE.sql in that
  hotel's own Supabase project.
- Never use a service_role or secret key in the browser app.
- Live project switching must be tested with valid credentials in each target
  Supabase project; syntax and ZIP integrity checks alone cannot prove live
  database connectivity.


VERSION 67 — RESERVATION PERSISTENCE & AUDIT JOURNAL CLEARING
- Removed automatic startup import of the latest Supabase Reservation Listing /
  Daily Report PDFs. Staff must explicitly choose an import action. This prevents
  original PDF data from overwriting check-ins, edits, room moves and folio data.
- Reservation JSON remains loaded from the selected hotel's pms_reservation_store
  and subsequent booking changes are synced to that table; localStorage remains
  an offline cache. Cloud-save debounce reduced to 250 ms.
- After a successful Run Audit or Save Audit Pack from Live PMS/POS data, a full
  audit snapshot is saved first. Entries up to the audit date are then marked as
  cleared from the operational Posting Journal / Journal Listing.
- No folio transaction is deleted: original postings, payments and credits remain
  in each room's Master / Extra Folio and continue to contribute to its balance.
  The archived Audit Pack retains the pre-clear journal snapshot.
- If the audit snapshot cannot be saved, the live journal is not cleared.
- No new SQL migration is required; V67 uses the existing pms_reservation_store
  schema. Confirm authenticated staff can read/upsert the property row under RLS.
- Service worker cache advanced to v67.
- Live Supabase connectivity, RLS and multi-device persistence must still be
  verified in the target hotel project; local syntax/ZIP tests cannot prove these.


V68 UPDATE – FULL ROOM INVENTORY RECOVERY
The official room list is now restored even if browser storage previously contained only a partial list such as PSUR. PWA cache version updated to v68. See V68-FULL-ROOM-INVENTORY-FIX.txt.


V69 UPDATE – RELIABLE SUPABASE RESERVATION SAVE QUEUE
V69 strengthens reservation cloud persistence with a queued newest-snapshot save, automatic retry after failures, offline queuing, and protection against remote updates replacing local unsynced changes. PDF imports remain manual; startup does not re-import the original PDF. See V69-RELIABLE-SUPABASE-RESERVATION-SYNC.txt.


VERSION 70 — DURABLE AND VERIFIED SUPABASE RESERVATION SYNC
- Pending reservation snapshots are saved to a property-specific local queue
  before the cloud request, so a browser close/restart can recover unsent work.
- Pending queue entries are removed only after Supabase is read back and the
  stored timestamp and reservation JSON are verified.
- The “All changes saved” status is now shown only after that verification.
- Manual reservation PDF import is retained; no startup PDF re-import is added.
- Existing Supabase reservation table and SQL setup are reused; no new SQL
  migration is required if the V69 reservation-store setup is already active.
- See V70-RELIABLE-SUPABASE-SYNC.txt for workflow, deployment, limitations,
  and the live-project test checklist.
- Static checks do not replace testing against the hotel's actual Supabase
  project. Concurrent full-snapshot edits from different devices remain
  last-write-wins and should not be made simultaneously to the same booking.


V71 CLOUD DIAGNOSTICS UPDATE (19 NOV 2026)
- Keeps the V70 durable local pending reservation queue and existing Supabase schema.
- Displays the actual Supabase/browser error message, code, details and hint when cloud load, save verification or polling fails.
- Adds a Retry cloud connection button to rerun the initial cloud connection.
- Clears the diagnostic only after a successful cloud read/write path.
- Bumps the PWA service-worker cache to v71 so clients request the updated app shell.
- Does not change the Supabase URL/key, table, RLS policies, reservation data format, or manual PDF import workflow.
- Static JavaScript syntax and ZIP integrity checks passed. Live Supabase connectivity still requires testing against the configured project.

VERSION 73 — COMPLETE OPERATIONAL PMS/POS CLOUD STATE
- Added additive public.pms_app_state_store for selected operational data keys.
- Keeps reservation snapshots in the existing pms_reservation_store workflow.
- Queues operational local writes durably and verifies each Supabase upsert by
  reading the returned JSONB value before clearing its queue entry.
- Restores cloud operational values on startup and reloads once so React state
  initializes from the restored records.
- Excludes staff passwords, Supabase credentials, auth/session tokens and the
  reservation snapshot from the new table.
INSTALL:
1. Back up the current V72 deployment and export a full PMS/POS backup.
2. Run V73-PMS-POS-CLOUD-STATE.sql in Supabase SQL Editor.
3. Deploy all ZIP contents together to the HTTPS website folder.
4. Sign in with a valid Supabase-authenticated staff account and wait for sync.
5. Test guest edits, folio debit/credit, POS sales, audit packs and shift closures.
SECURITY: The migration grants access to authenticated users only, but it does
not yet enforce property-level membership. Do not use one project for unrelated
hotel tenants without adding property-scoped RLS.


V76 ADMIN SUPABASE CONFIGURATION
Open Admin > System Backup, Restore & Audit > Supabase Configuration & Cloud Health.
Enter the Supabase Project URL and publishable/anon key, then choose Save & Reconnect.
Use Test Cloud Connection to check read access to pms_app_state_store.
Configure each device separately. Never enter a service_role key in the browser.
See V76-ADMIN-SUPABASE-CONFIGURATION.txt.

V77 CLOUD SAVE VERIFICATION FIX
See V77-CLOUD-SAVE-VERIFICATION-FIX.txt for the V77 changes and deployment test steps. V77 normalizes JSON comparisons, verifies the returned property/key/value, preserves differing local data rather than overwriting it with a cloud snapshot, and retries queued writes automatically after reconnect or app reopen. No new SQL migration is required; retain the existing V73 pms_app_state_store table and RLS policies.


VERSION 78 — NEXT GENERATION OPERATIONS HUB (FOUNDATION)
- Adds a dedicated Next Gen Hub entry in the main navigation.
- Provides one overview linking to the existing PMS dashboard, POS, Manager Dashboard, Reports and Admin/cloud settings.
- Clearly distinguishes currently available V77 foundations from automation and role-control expansions that still require staged implementation and validation.
- Does not alter reservations, folios, postings, payments, sales, room configuration records, Supabase schema or existing permission behavior.
- No SQL migration is required.
- Advances the PWA shell/runtime cache to v78.
INSTALL / TEST:
1. Back up the deployed V77 files and export PMS/POS data before deployment.
2. Deploy all files in this ZIP together to the same HTTPS website folder.
3. Reload the app online; open Next Gen Hub from the top navigation.
4. Test each module shortcut and verify existing PMS/POS workflows independently.
5. Keep V77 available for rollback until all live-device and Supabase tests pass.
NOTE: This is the V78 integration foundation, not completion of all six roadmap expansions. Scheduled automation and granular role-based enforcement are not claimed as newly implemented in this release. Live Supabase verification must be performed against the configured project.


============================================================
V79 STAGING REPAIR — IMPORTANT DEPLOYMENT NOTICE
============================================================
This ZIP is a separate staging build. Do not deploy it over the live Lynnaya
site. It has no built-in production Supabase fallback and blocks the known
production project ID ylbkohccjgpknfunvrgo. It stores connection details under
lynnaya_v79_staging_supabase_config_v1, separate from the existing production
configuration key.

Run these scripts in order in a NEW staging Supabase project only:
1. V79-STAGING-STAFF-AUTH-BOOTSTRAP.sql
2. Create a dedicated staging Auth user in Supabase Dashboard.
3. Edit and run V79-STAGING-MAIN-ADMIN-BOOTSTRAP.sql.
4. Verify the profile, then run V79-OPERATIONS-FOUNDATION.sql.

Deploy this ZIP to a separate Netlify staging site. The current UI remains the
V78-derived shell; V79 operations screens and workflows are not fully wired.
No live Supabase database or Netlify deployment was modified while preparing
this package.


V80 FINANCIAL TRANSACTION LEDGER PATCH
--------------------------------------
See V80-DEPLOYMENT-AND-TEST-GUIDE.txt and run
V80-FINANCIAL-TRANSACTION-LEDGER.sql after the V79 operations foundation.
V80 changes POS sale posting to require a confirmed, balanced Supabase journal
transaction before success is shown. At startup, POS sale history is recovered
from the permanent financial ledger and reconciled to the existing V73 state
snapshot. This is an additive staging patch; test with clearly marked TEST sales
before any live use. It does not yet migrate every legacy front-desk posting,
payment, refund, or void into the new ledger.


V80 USER ADMINISTRATION PATCH
-----------------------------
See V80-USER-ADMIN-DEPLOYMENT.txt. Run V80-USER-ADMIN-SUPABASE.sql and deploy
the supabase/functions/swift-service Edge Function before testing User
Administration. Do not expose the Supabase service-role key in the PWA.


============================================================
V80 — EMAIL-BASED STAFF AUTHENTICATION REPAIR (STAGING)
============================================================
- Staff login now accepts registered email addresses only; no username to
  @staff.lynnaya.local translation is performed by the login screen.
- User Administration creates Supabase Auth users with real email addresses
  and matching active pms_staff_profiles rows.
- New account passwords require at least 6 characters. Six-digit numeric
  passwords are accepted when the Supabase Auth password policy permits them.
  Four-character passwords are not supported by hosted Supabase Auth.
- No extra confirmation prompt is added to normal staff login. Staff profiles
  must remain active, and account-management actions remain Admin-only.
- See V80-USER-ADMIN-DEPLOYMENT.txt for deployment, testing, and migration
  instructions for older @staff.lynnaya.local accounts.

V80 STABILITY REPAIR ADDENDUM
See V80-STABILITY-REPAIR-DEPLOYMENT-GUIDE.txt and run
V80-AUTHENTICATED-RESERVATION-AND-NEWSFEED-REPAIR.sql only after the V79
operations foundation and V80 user-admin SQL have been installed in the SAME
Supabase project. This addendum does not change the app's staging isolation.
