# AGENTS.md — context for AI coding agents working on Nova

Read this file before changing anything. It is the shared context for every AI tool (Claude, Codex, Cursor, Copilot, Gemini, …) working on this repo. Keep it current: when you change something it describes, update it in the same commit.

## 1. What Nova is

Nova (نووا, https://nova-academy.ir) is a Persian (RTL) educational-counselling platform for Iranian high-school students (grades 9–12, Konkur prep). Counselors write weekly study plans, students tick activities and report minutes/tests, admins handle registration, payment receipts, renewals and counselor assignment. There are also exams, biology notes for sale (جزوه), a magazine/news/podcasts, and support chat.

Roles (`public.app_role`): `student`, `counselor`, `admin`, `content_manager`, `exam_designer`, `support_agent` (+ a super-admin flag). Each role has its dashboard under `app/dashboard/<role>`.

## 2. Hard rules (non-negotiable)

1. **Branch:** the deployed branch is `arena/9639a778-nova`. Work only there (or on a feature branch merged into it). **Never push to or touch `main`** — it is stale since 2026-10-20 and is not deployed.
2. **Never delete data** from the production database (rows or storage files). Not even "cleanup". If something must go, archive/flag it, or leave it to the owner to do by hand. Schema changes must not drop data.
3. **No production DB change or push without the owner's explicit yes.** Write a migration **and a rollback file** for every DB change, test it inside `BEGIN … ROLLBACK` first, then apply.
4. **Audit before you change.** The owner dislikes trial-and-error on production. Read the live function/table definition first (see `supabase/schema/live_schema.sql`), understand all callers, then make one correct change.
5. **Never weaken security:** new functions in `public` must `revoke all … from public, anon` and grant only to `authenticated` unless they are truly public. RLS stays on for every table. No service-role key in the app.
6. UI copy is Persian; talk to the owner in Persian. Don't rename people, courses or subjects.

## 3. Stack and layout

- Next.js 15 (App Router), React 19, TypeScript, plain CSS files (`app/*.css`, some CSS modules). Font: Estedad.
- Supabase (Postgres + Auth + Storage), via `@supabase/ssr`. Phone OTP login (SMS via Melipayamak through an auth hook) and email login.
- ImageKit for images. pdf.js 3.11 for PDF viewing (`scripts/setup-pdfjs.cjs` runs before dev/build).
- `middleware.ts` refreshes the Supabase session and handles return paths (cookie `nova_course_return`).
- `app/` routes, `components/` UI (`components/dashboard/*` for panels), `lib/` logic and data loaders (`lib/load-*.ts`), `docs/` feature notes (older, partly outdated), `tests/` (node test runner, `.test.cjs/.ts`, DOM and browser tests), `supabase/migrations/` (historical), `supabase/schema/live_schema.sql` (current truth).

## 4. Database

- Production project: Supabase, region eu-central-1 (Frankfurt). Moved from Tokyo on 2026-11-27.
- **`supabase/migrations/` is NOT complete.** Since late Nov 2026 many changes were applied directly to production. `supabase/schema/live_schema.sql` is a structure-only snapshot (tables, constraints, indexes, all functions, triggers, RLS policies, grants, storage buckets) generated from the live DB on 2026-12-13. Use it as the source of truth; regenerate it after DB changes. It contains no data.
- Pattern: tables mostly live in schema `private` (not exposed by PostgREST). The app talks to the DB through `public` RPC functions that are `SECURITY DEFINER`, `set search_path = ''`, and check the caller themselves (`private.current_user_role()`, `auth.uid()`, helpers like `private.counselor_currently_assigned`, `private.study_budget_access`).
- Optimistic concurrency: many save RPCs take a base version/id and raise SQLSTATE `40001` when stale; the UI shows "refresh" messages for it.
- Planner calls from the browser go through `app/api/planner/route.ts` (same-origin proxy with the user's session) via `lib/planner-api-client.ts`, which only supports `rpc()`.
- Dates: stored as ISO Gregorian dates, shown in the Jalali calendar (`lib/persian-date.ts`), Tehran time (`tehranToday()`).

## 5. Main features and where they live

- **Weekly planner** (counselor): `app/dashboard/counselor/plans`, `components/dashboard/planner-*`, `lib/planner-*`. Drafts autosave, publish is atomic; published plans of one student must not overlap in dates (trigger `private.prevent_plan_window_overlap`, error 23P01, message in `lib/planner-overlap-message.ts`). Counselors may edit the past up to 28 days (ticked items and exams locked).
- **Student panel**: `app/dashboard/student`, ticks activities, reports actual minutes/tests, daily notes.
- **Daily schedule + focus timer (برنامهٔ امروز من / حالت تمرکز)**: `components/dashboard/study-day-planner.tsx` (only for the student, only today, in the daily view), pure scheduler `lib/study-day-schedule.ts`, server actions `app/dashboard/student/study-timer-actions.ts`, styles `app/study-day.css`. The scheduler arranges today's unfinished boxes between wake and end time (parts ≤90 min split evenly, 30-min breaks, lunch/dinner, linked/standalone exams and the student's busy blocks fixed); settings live in the browser's localStorage. Minutes that don't fit are shown with options (shorter breaks / later end), never dropped. The timer writes `private.study_sessions` through `study_timer_*` RPCs (migration 267, rollback in `supabase/rollbacks/`): one active timer per student, auto-stop 30 min after the planned length or after a 20-min pause, Tehran day. The timer never ticks a box: the student confirms, which calls the normal `togglePlanItemCompletion`. Days without boxes get a free timer. Focus UI is English (owner/Yas decision); the plan part stays Persian. Presence detection (optional, owner 2026-12-17; migration 269): the first Start Focus shows a one-time sheet (Use Camera / Not now), and the choice is saved per device in localStorage `nova.presence.camera.v1`. The camera control is a white row under the focus card (not inside it) with a Turn off/Turn on button. When on, the camera runs while a session is open. An empty frame never pauses until a face has been seen steadily once in the session (phone lying flat / camera aimed away). Offline-first timer (migration 272, 2026-12-18): every timer action (start/pause/presence pause/resume/stop) applies on the device at once (lib/study-timer-local.ts applyEvents) and is queued in localStorage `nova-study-queue:<studentId>` with its time from a trusted clock (last server time + performance.now, so changing the phone clock does nothing); public.study_timer_sync(events) replays the queue in order, clamps each time to [last change, now] and 12 h back, skips replays, and keeps the auto-stop rules. No connection text anywhere in the UI. Network drops to Supabase (AuthRetryableFetchError) are not sign-outs: middleware lets them through, timer actions return error "offline" instead of redirecting, the planner keeps its last state and retries; every server-action call in the planner is try/caught. `lib/study-presence.ts` (pure rules: near-instant: pause after 0.6 s without a face, resume after 0.4 s with one, sampled every 200 ms (owner removed the 1.5 s wait); owner: no away-time text anywhere in the UI) and `lib/presence-camera.ts` (MediaPipe face detector only: seated = face in frame; a person-box check kept seeing a standing student, so it was dropped; on-device, files self-hosted in `public/mediapipe/1.4.0/` because of CDN blocks; no frame leaves the device). The camera runs only while a session is open; an empty desk calls `study_timer_presence_pause` (back-dated, capped at 10 s, never before the last resume), and coming back auto-resumes only a pause with `paused_by = 'presence'`. When upgrading `@mediapipe/tasks-vision`, copy the new wasm into a new versioned folder.
- **Timer on other days' boxes** (migration 274, `lib/study-other-days.ts`): under today's schedule a closed section «باکس‌های روزهای دیگر» (tabs روزهای قبل/بعد) lists the student's undone boxes from 7 days back to 7 days ahead (linked exam boxes excluded); the timer and camera run on them as on today's, and the focus card shows a pill «از فردا»/«از دیروز»/«از <weekday>». The server allows timing those boxes (study_day stays the day the timer ran). A box up to 7 days ahead can be ticked done early only after it has a timer session; past boxes as before.
- **Exam PDFs for counselors** (`app/dashboard/counselor/exam-pdfs`, `lib/exam-pdfs.ts`, nav chip «PDF آزمون‌ها»): the counselor picks one of their students and gets the question booklet PDFs of that student's published booklet exams that start within 7 days or are open now and not yet submitted, at the student's own time (extension, then planner exam box, then the exam). RPC `counselor_student_exam_pdfs` (migration 273) returns only `pdf_url`, never `explanation_pdf_url`/`key_answers`.
- **Annual study budget (بودجه‌بندی سالانه)**: `lib/study-budget.ts`, `components/dashboard/study-budget-*.tsx`, editor at `app/dashboard/counselor/students/[studentId]/budget`. RPCs `study_budget_get/save/remove/set_chapter/catalog`. Months run from the start day to the same Jalali day next month. Subject rows have chapters + target tests + target hours; actual hours/tests come automatically from ticked weekly-plan items of that subject in that month, **only from the row's own chapters** (a row with no chapters counts the whole subject; migration 275). Every row (subject or review) may carry an optional counselor `note` (max 500 chars, migration 276), shown to the student in an orange «توضیحات مشاور» box only when it's not empty. «زیست جانوری» (migration 277) is a chapter of «زیست‌شناسی ۳» in lib/study-catalog.ts (weekly plan) and in the budget catalog (study_budget_catalog_rows union); one subject may appear twice per month only with non-overlapping chapters (checked in study_budget_save and the editor). A row whose only chapter is جانوری is titled «زیست جانوری». Subject rows may name an optional course «دوره» (migration 278, column course; list in lib/study-budget.ts budgetCourses and the DB check, keep both in sync); the student sees a «دوره: …» chip only when set. Review parts never carry a course. **Review parts (پارت جمع‌بندی) have no hours/tests** — only chapter ticks; their study time counts in the subject row. Both counselor and student can tick chapters. Saving creates a new revision (old one superseded, never deleted). If there is no budget, nothing is shown.
- **Registration, receipts, renewals**: `app/dashboard/admin/registrations`, `app/dashboard/registration`, `lib/renewal-status.ts`. After 4 published plans since approval/last renewal the student is asked to renew; admin's review list «نیازمند بررسی ادامه یا توقف خدمات» is the single place to approve renewal receipts. A resume/continue event also closes any pending renewal receipt (trigger on `private.student_service_events`). Some counselors' students are exempt (`private.renewal_exempt_counselors`, per-student overrides). Renewal price: without the code = `course_offer_settings.monthly_price` × months; with the 15% renewal code = fixed `renewal_discount_price` × months (admin's list, not an exact 15%; migration 266, rollback in `supabase/rollbacks/`).
- **Biology notes store**: `lib/biology-notes.ts`, `components/biology-*`, content-manager desk at `app/dashboard/content_manager/biology-notes`. Fixed prices for discount tiers in DB.
- **Exams / exam designer**: `app/dashboard/exam_designer`, `lib/exam-*`.
- **Editorial** (news, magazine, podcasts): `app/news`, `app/mag`, `app/podcasts`, content manager dashboard.

## 6. Deployment

- Hosted on Runflare (Pishgaman, Tehran datacenter), NextJS service, Node 22. **No auto-deploy:** after pushing, the owner must press Redeploy in Runflare. Always tell them.
- Domain DNS on Cloudflare (DNS-only A records to Runflare). Hosts outside Iran are unreliable for Iranian ISPs — test reachability from Iran (e.g. check-host.net Iran nodes) before recommending any host change.
- Env vars (names only): `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, `IMAGEKIT_PUBLIC_KEY`, `IMAGEKIT_PRIVATE_KEY`, `NEXT_PUBLIC_IMAGEKIT_URL_ENDPOINT`, `NODE_ENV=production`. Changing `NEXT_PUBLIC_*` requires a rebuild. Never commit values.
- `wrangler.jsonc` / `open-next.config.ts` are from an older Cloudflare Workers setup and are not the current deployment.

## 7. Working conventions

- Commit messages: short English imperative ("Study budget: …"). Small focused commits.
- Run `npx tsc --noEmit -p .` before committing; run related tests with `node scripts/run-tests.cjs` or the single test file.
- For UI changes, check mobile and desktop and RTL layout. For the PDF viewer, test Chromium, WebKit and Firefox.
- Persian digits in UI (`persianNumber.format`), Latin digits in stored values.
- Duplicate-account pattern: some students have an older email account and a newer phone account; data may need to be moved (never deleted).

## 8. Things that are pending / known

- Repo migrations drift from production (see §4).
- Possible speed work: cache the home page, narrow the middleware matcher (branches `perf/*` exist).
- `docs/` files predate many changes; prefer code + live schema when they disagree.
