# AllICanEat Workspace

A shared workspace for internal tasks, projects, and restaurant partner operations. The interface is built with React, TypeScript, and Vite, with Supabase for shared data and Tauri 2 for the desktop shell.

## Run locally

Requirements: Node.js 20.19+ or 22.12+, npm.

```powershell
npm.cmd install
npm.cmd run dev
```

Vite serves the app at `http://localhost:5173`. Without Supabase configuration the app shows empty states and does not save workspace data locally.

## Supabase setup

1. Copy `.env.example` to `.env.local` and set `VITE_SUPABASE_URL` and the public publishable/anon key.
2. Review and apply the SQL files in `supabase/migrations/` in timestamp order. Check for existing tables before applying them.
3. Create the first auth user, sign in, and create the team workspace in Settings. Add later users to the workspace membership table. The in-app invite flow is not implemented yet.

The restaurant onboarding checklist requires migration `202611280001_restaurant_onboarding_tasks.sql`. Until that migration is applied, the onboarding page displays a setup notice and checklist changes cannot be saved.

Never put a Supabase `service_role` key in the client app. Local environment files are ignored by Git; only the empty `.env.example` is intended for version control.

## Available features

- Supabase authentication and shared workspace bootstrap
- Task and project creation, status changes, and removal
- Restaurant CRM pipeline with editable partner stage
- Onboarding queue for restaurants in the Onboarding stage
- Restaurant-specific onboarding checklists (requires the migration above)
- Realtime updates for workspace records

Calendar, support, content, operations, and some product sections are still placeholders. A full two-user acceptance test has not been completed.

## Windows desktop build

Tauri builds require Rust stable, MSVC C++ Build Tools, and WebView2 Runtime. After installing those prerequisites:

```powershell
npm.cmd run tauri -- build
```

The NSIS installer is generated under `src-tauri/target/release/bundle/nsis/`.

## GitHub Pages

The repository workflow in `.github/workflows/deploy-pages.yml` builds the Vite app for `https://webkassel.github.io/workspace/` and publishes the `dist/` artifact. In repository Settings > Pages, set the publishing source to GitHub Actions.

To connect the deployed app to Supabase, add repository Actions variables named `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. The app can render without them, but it will show the backend setup notice and will not load shared data.
