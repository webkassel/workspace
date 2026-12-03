# Implementation Status

Updated: 2026-12-03

## Implemented

- Responsive German-language React and TypeScript workspace UI.
- Supabase password login, persistent browser session, first-workspace bootstrap, and shared workspace data.
- Task and project CRUD, restaurant CRM entries, and editable restaurant lifecycle status.
- Restaurant-Onboarding page lists CRM restaurants whose stage is Onboarding. Each restaurant has a dedicated checklist UI to add, complete, and remove setup steps.
- Migration for persistent onboarding checklist items is available at `supabase/migrations/202611280001_restaurant_onboarding_tasks.sql`. It must be applied in Supabase before the checklist can save or load items.
- Realtime listeners for shared tasks, projects, restaurants, and onboarding checklist items.
- Tauri 2 and Rust desktop project scaffold.

## Still open

- Apply the onboarding checklist migration to the Supabase project.
- Complete a two-user end-to-end check with both founders.
- Build and verify the Windows installer; Rust/MSVC build prerequisites may be needed on the build machine.
- Implement the remaining placeholder areas, including support workflows, content planning, calendar management, and restaurant-specific CRM details.
- Add in-app user invitations and full team role management.

## Security and configuration

- Supabase URL and public anon/publishable key are configured locally in ignored `.env.local`; do not commit this file.
- No `service_role` key is used by the client app.
- Row-level security is defined in the SQL migrations.

## Build

- `npm.cmd run build` completed successfully on 2026-12-03.
- Automated tests are not configured.
