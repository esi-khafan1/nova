-- Live schema snapshot of the Nova production database (structure only, no data).
-- Generated 2026-12-13 from the live DB because supabase/migrations is NOT complete:
-- many changes were applied directly. Treat this file as the source of truth for structure.

-- ===== ENUMS =====
create type public.app_role as enum ('student', 'counselor', 'admin', 'exam_designer', 'content_manager', 'support_agent');
create type public.approval_status as enum ('pending', 'approved', 'rejected');
create type public.consultation_status as enum ('pending', 'accepted', 'completed', 'cancelled');
create type public.content_status as enum ('draft', 'published', 'archived');
create type public.exam_audience as enum ('own_students', 'all_assigned_students');
create type public.exam_mode as enum ('multiple_choice', 'pdf', 'booklet');
create type public.resource_type as enum ('konkur', 'final_exam');
create type public.study_activity_type as enum ('lesson', 'notes', 'practice_tests', 'class', 'exam', 'review', 'homework', 'summary', 'other', 'exam_analysis', 'simulation_exam', 'offline_class', 'textbook_reading', 'exam_troubleshooting', 'external_simulation_exam', 'makeup');
create type public.study_field as enum ('mathematics', 'experimental_sciences', 'humanities', 'arts', 'foreign_languages');

-- ===== TABLES =====
create table private.admin_receipt_uploads (
  id bigint not null,
  student_id uuid not null,
  admin_id uuid not null,
  receipt_path text not null,
  previous_receipt_path text,
  uploaded_at timestamp with time zone not null default now(),
  constraint admin_receipt_uploads_pkey PRIMARY KEY (id)
);
create table private.archived_content_events (
  id bigint not null,
  kind text not null,
  content_id uuid not null,
  manager_id uuid not null,
  action text not null,
  reason text,
  payload jsonb not null,
  created_at timestamp with time zone not null default now(),
  constraint archived_content_events_manager_id_fkey FOREIGN KEY (manager_id) REFERENCES profiles(id),
  constraint archived_content_events_pkey PRIMARY KEY (id)
);
alter table private.archived_content_events enable row level security;
create table private.biology_discount_gate (
  singleton boolean not null default true,
  constraint biology_discount_gate_pkey PRIMARY KEY (singleton),
  constraint biology_discount_gate_singleton_check CHECK (singleton)
);
alter table private.biology_discount_gate enable row level security;
create table private.biology_notes (
  id uuid not null default gen_random_uuid(),
  title text not null,
  grade smallint not null,
  cover_path text,
  pdf_path text,
  price bigint,
  published boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  price_40 bigint,
  price_60 bigint,
  archived boolean not null default false,
  constraint biology_notes_grade_check CHECK ((grade = ANY (ARRAY[10, 11, 12]))),
  constraint biology_notes_pkey PRIMARY KEY (id),
  constraint biology_notes_price_40_check CHECK (((price_40 IS NULL) OR (price_40 >= 1000))),
  constraint biology_notes_price_60_check CHECK (((price_60 IS NULL) OR (price_60 >= 1000))),
  constraint biology_notes_price_check CHECK (((price >= 1000) AND (price <= 1000000000))),
  constraint biology_notes_title_check CHECK (((char_length(btrim(title)) >= 2) AND (char_length(btrim(title)) <= 160)))
);
alter table private.biology_notes enable row level security;
create table private.biology_orders (
  id uuid not null default gen_random_uuid(),
  student_id uuid,
  note_id uuid not null,
  title text not null,
  base_price bigint not null,
  discount_percent smallint not null,
  payable bigint not null,
  status text not null,
  expires_at timestamp with time zone not null,
  receipt_path text,
  receipt_name text,
  rejection_reason text,
  created_at timestamp with time zone not null default now(),
  reviewed_at timestamp with time zone,
  reviewed_by uuid,
  constraint biology_orders_base_price_check CHECK ((base_price >= 0)),
  constraint biology_orders_check CHECK ((((status = 'reserved'::text) AND (receipt_path IS NULL)) OR (status = 'expired'::text) OR ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text])) AND (receipt_path IS NOT NULL)))),
  constraint biology_orders_discount_percent_check CHECK ((discount_percent = ANY (ARRAY[0, 40, 60]))),
  constraint biology_orders_note_id_fkey FOREIGN KEY (note_id) REFERENCES private.biology_notes(id),
  constraint biology_orders_payable_check CHECK ((payable >= 0)),
  constraint biology_orders_pkey PRIMARY KEY (id),
  constraint biology_orders_receipt_path_key UNIQUE (receipt_path),
  constraint biology_orders_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint biology_orders_status_check CHECK ((status = ANY (ARRAY['reserved'::text, 'pending'::text, 'approved'::text, 'rejected'::text, 'expired'::text]))),
  constraint biology_orders_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE SET NULL
);
alter table private.biology_orders enable row level security;
create table private.content_archive_events (
  id bigint not null,
  kind text not null,
  content_id uuid not null,
  manager_id uuid not null,
  payload jsonb not null,
  created_at timestamp with time zone not null default now(),
  constraint content_archive_events_manager_id_fkey FOREIGN KEY (manager_id) REFERENCES profiles(id),
  constraint content_archive_events_pkey PRIMARY KEY (id)
);
alter table private.content_archive_events enable row level security;
create table private.content_review_events (
  id bigint not null,
  submission_id uuid not null,
  version integer not null,
  reviewer_id uuid not null,
  decision text not null,
  reason text,
  payload jsonb not null,
  created_at timestamp with time zone not null default now(),
  constraint content_review_events_pkey PRIMARY KEY (id),
  constraint content_review_events_reviewer_id_fkey FOREIGN KEY (reviewer_id) REFERENCES profiles(id),
  constraint content_review_events_submission_id_fkey FOREIGN KEY (submission_id) REFERENCES content_submissions(id)
);
alter table private.content_review_events enable row level security;
create table private.course_closed_fields (
  study_field study_field not null,
  closed_at timestamp with time zone not null default now(),
  constraint course_closed_fields_pkey PRIMARY KEY (study_field)
);
create table private.course_offer_settings (
  grade smallint not null,
  plan text not null,
  discount_percent smallint not null,
  monthly_price integer not null,
  renewal_discount_price integer,
  constraint course_offer_settings_discount_percent_check CHECK (((discount_percent >= 0) AND (discount_percent <= 100))),
  constraint course_offer_settings_grade_check CHECK (((grade >= 9) AND (grade <= 12))),
  constraint course_offer_settings_monthly_price_check CHECK (((monthly_price >= 0) AND (monthly_price <= 100000000) AND ((monthly_price % 10000) = 0))),
  constraint course_offer_settings_pkey PRIMARY KEY (grade, plan),
  constraint course_offer_settings_plan_check CHECK ((plan = ANY (ARRAY['base'::text, 'progress'::text]))),
  constraint course_offer_settings_renewal_discount_price_check CHECK (((renewal_discount_price IS NULL) OR ((renewal_discount_price >= 0) AND (renewal_discount_price <= 100000000) AND ((renewal_discount_price % 10000) = 0))))
);
alter table private.course_offer_settings enable row level security;
create table private.course_sale_status (
  singleton boolean not null default true,
  reservation boolean not null default false,
  sold_out boolean not null default false,
  constraint course_sale_status_pkey PRIMARY KEY (singleton),
  constraint course_sale_status_singleton_check CHECK (singleton)
);
alter table private.course_sale_status enable row level security;
create table private.password_recovery_requests (
  id bigint not null,
  actor_id uuid not null,
  target_id uuid not null,
  created_at timestamp with time zone not null default now(),
  constraint password_recovery_requests_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint password_recovery_requests_pkey PRIMARY KEY (id),
  constraint password_recovery_requests_target_id_fkey FOREIGN KEY (target_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.password_recovery_requests enable row level security;
create table private.performance_debug_access (
  user_id uuid not null,
  expires_at timestamp with time zone not null,
  constraint performance_debug_access_pkey PRIMARY KEY (user_id),
  constraint performance_debug_access_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.performance_debug_access enable row level security;
create table private.planner_first_item_ticks (
  item_id uuid not null,
  student_id uuid not null,
  first_checked_at timestamp with time zone not null,
  constraint planner_first_item_ticks_pkey PRIMARY KEY (item_id),
  constraint planner_first_item_ticks_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
create table private.planner_item_extras (
  item_id uuid not null,
  data jsonb not null,
  constraint planner_item_extras_data_check CHECK ((jsonb_typeof(data) = 'object'::text)),
  constraint planner_item_extras_item_id_fkey FOREIGN KEY (item_id) REFERENCES weekly_plan_items(id) ON DELETE CASCADE,
  constraint planner_item_extras_pkey PRIMARY KEY (item_id)
);
create table private.planner_personal_presets (
  id uuid not null default gen_random_uuid(),
  counselor_id uuid not null,
  kind text not null,
  name text not null,
  payload jsonb not null,
  pinned boolean not null default false,
  revision bigint not null default 1,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint planner_personal_presets_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint planner_personal_presets_kind_check CHECK ((kind = ANY (ARRAY['block'::text, 'pattern'::text, 'week'::text]))),
  constraint planner_personal_presets_name_check CHECK (((char_length(name) >= 1) AND (char_length(name) <= 120) AND (name = btrim(name)))),
  constraint planner_personal_presets_payload_check CHECK (((jsonb_typeof(payload) = 'object'::text) AND (octet_length((payload)::text) <= 200000))),
  constraint planner_personal_presets_pkey PRIMARY KEY (id),
  constraint planner_personal_presets_revision_check CHECK ((revision > 0))
);
create table private.planner_review_completions (
  item_id uuid not null,
  review_offset smallint not null,
  completed_at timestamp with time zone not null default now(),
  constraint planner_review_completions_item_id_fkey FOREIGN KEY (item_id) REFERENCES weekly_plan_items(id) ON DELETE CASCADE,
  constraint planner_review_completions_pkey PRIMARY KEY (item_id, review_offset),
  constraint planner_review_completions_review_offset_check CHECK ((review_offset = ANY (ARRAY[1, 3, 7])))
);
create table private.planner_review_history (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  source_item_id uuid not null,
  review_offset smallint not null,
  due_date date not null,
  subject text not null,
  chapter text,
  topics jsonb not null default '[]'::jsonb,
  completed boolean not null default true,
  completed_at timestamp with time zone not null,
  constraint planner_review_history_pkey PRIMARY KEY (id),
  constraint planner_review_history_review_offset_check CHECK ((review_offset = ANY (ARRAY[1, 3, 7]))),
  constraint planner_review_history_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
create table private.planner_review_v2_completions (
  item_id uuid not null,
  student_id uuid not null,
  completed_at timestamp with time zone not null default now(),
  constraint planner_review_v2_completions_pkey PRIMARY KEY (item_id),
  constraint planner_review_v2_completions_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
create table private.planner_seed_installations (
  seed_key text not null,
  constraint planner_seed_installations_pkey PRIMARY KEY (seed_key)
);
create table private.planner_spaced_reviews (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  source_item_id uuid not null,
  review_offset smallint not null,
  due_date date not null,
  subject text not null,
  chapter text,
  topics jsonb not null default '[]'::jsonb,
  review jsonb not null,
  completed_at timestamp with time zone,
  cancelled_at timestamp with time zone,
  constraint planner_spaced_reviews_pkey PRIMARY KEY (id),
  constraint planner_spaced_reviews_review_check CHECK ((jsonb_typeof(review) = 'object'::text)),
  constraint planner_spaced_reviews_review_offset_check CHECK ((review_offset = ANY (ARRAY[3, 7, 30, 90]))),
  constraint planner_spaced_reviews_source_item_id_review_offset_key UNIQUE (source_item_id, review_offset),
  constraint planner_spaced_reviews_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint planner_spaced_reviews_topics_check CHECK ((jsonb_typeof(topics) = 'array'::text))
);
alter table private.planner_spaced_reviews enable row level security;
create table private.planner_topic_bank (
  id uuid not null default gen_random_uuid(),
  edition text not null,
  study_field text not null,
  grade text not null,
  preparation_track text not null,
  subject text not null,
  chapter text not null,
  title text not null,
  page_start integer,
  page_end integer,
  "position" integer not null,
  revision bigint not null default 1,
  updated_at timestamp with time zone not null default now(),
  hidden_from_selection boolean not null default false,
  constraint planner_topic_bank_chapter_check CHECK (((char_length(chapter) >= 1) AND (char_length(chapter) <= 160) AND (chapter = btrim(chapter)))),
  constraint planner_topic_bank_check CHECK ((((page_start IS NULL) AND (page_end IS NULL)) OR ((page_start IS NOT NULL) AND (page_end IS NOT NULL) AND ((page_start >= 1) AND (page_start <= 9999)) AND ((page_end >= page_start) AND (page_end <= 9999))))),
  constraint planner_topic_bank_edition_check CHECK ((edition ~ '^14[0-9]{2}$'::text)),
  constraint planner_topic_bank_grade_check CHECK ((grade = ANY (ARRAY['9'::text, '10'::text, '11'::text, '12'::text, 'comprehensive'::text]))),
  constraint planner_topic_bank_pkey PRIMARY KEY (id),
  constraint planner_topic_bank_position_check CHECK ((("position" >= 0) AND ("position" <= 10000))),
  constraint planner_topic_bank_preparation_track_check CHECK ((preparation_track = ANY (ARRAY['konkur'::text, 'final_exam'::text]))),
  constraint planner_topic_bank_revision_check CHECK ((revision > 0)),
  constraint planner_topic_bank_study_field_check CHECK ((study_field = ANY (ARRAY['all'::text, 'mathematics'::text, 'experimental_sciences'::text, 'humanities'::text, 'arts'::text, 'foreign_languages'::text]))),
  constraint planner_topic_bank_subject_check CHECK (((char_length(subject) >= 1) AND (char_length(subject) <= 100) AND (subject = btrim(subject)))),
  constraint planner_topic_bank_title_check CHECK (((char_length(title) >= 1) AND (char_length(title) <= 160) AND (title = btrim(title))))
);
create table private.planner_week_extras (
  plan_id uuid not null,
  data jsonb not null,
  constraint planner_week_extras_data_check CHECK ((jsonb_typeof(data) = 'object'::text)),
  constraint planner_week_extras_pkey PRIMARY KEY (plan_id),
  constraint planner_week_extras_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES weekly_plans(id) ON DELETE CASCADE
);
create table private.planner_working_drafts (
  counselor_id uuid not null,
  student_id uuid not null,
  week_start date not null,
  plan_id uuid,
  base_plan_updated_at timestamp with time zone,
  snapshot jsonb not null,
  revision bigint not null default 1,
  updated_at timestamp with time zone not null default now(),
  constraint planner_working_drafts_check CHECK (((plan_id IS NULL) = (base_plan_updated_at IS NULL))),
  constraint planner_working_drafts_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint planner_working_drafts_pkey PRIMARY KEY (counselor_id, student_id, week_start),
  constraint planner_working_drafts_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES weekly_plans(id) ON DELETE CASCADE,
  constraint planner_working_drafts_revision_check CHECK ((revision > 0)),
  constraint planner_working_drafts_snapshot_check CHECK ((jsonb_typeof(snapshot) = 'object'::text)),
  constraint planner_working_drafts_snapshot_check1 CHECK ((octet_length((snapshot)::text) <= 200000)),
  constraint planner_working_drafts_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
create table private.renewal_discount_attempts (
  student_id uuid not null,
  window_start timestamp with time zone not null default now(),
  attempts integer not null default 0,
  constraint renewal_discount_attempts_attempts_check CHECK ((attempts >= 0)),
  constraint renewal_discount_attempts_pkey PRIMARY KEY (student_id),
  constraint renewal_discount_attempts_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.renewal_discount_attempts enable row level security;
create table private.renewal_discount_secret (
  singleton boolean not null default true,
  salt bytea not null,
  digest bytea not null,
  constraint renewal_discount_secret_digest_check CHECK ((octet_length(digest) = 32)),
  constraint renewal_discount_secret_pkey PRIMARY KEY (singleton),
  constraint renewal_discount_secret_salt_check CHECK ((octet_length(salt) = 32)),
  constraint renewal_discount_secret_singleton_check CHECK (singleton)
);
alter table private.renewal_discount_secret enable row level security;
create table private.renewal_discount_secret_backup (
  saved_at timestamp with time zone,
  singleton boolean,
  salt bytea,
  digest bytea
);
create table private.renewal_exempt_counselors (
  counselor_id uuid not null,
  created_at timestamp with time zone not null default now(),
  constraint renewal_exempt_counselors_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id),
  constraint renewal_exempt_counselors_pkey PRIMARY KEY (counselor_id)
);
create table private.renewal_exempt_student_overrides (
  student_id uuid not null,
  created_at timestamp with time zone not null default now(),
  constraint renewal_exempt_student_overrides_pkey PRIMARY KEY (student_id),
  constraint renewal_exempt_student_overrides_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id)
);
create table private.renewal_quotes (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  grade smallint not null,
  study_field text,
  course_type text not null,
  months smallint not null,
  base_price bigint not null,
  discount_percent smallint not null,
  payable_price bigint not null,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null default (now() + '24:00:00'::interval),
  constraint renewal_quotes_base_price_check CHECK ((base_price >= 0)),
  constraint renewal_quotes_check CHECK ((((grade = 9) AND (study_field IS NULL)) OR ((grade <> 9) AND (study_field = ANY (ARRAY['mathematics'::text, 'experimental_sciences'::text, 'humanities'::text]))))),
  constraint renewal_quotes_course_type_check CHECK ((course_type = ANY (ARRAY['base'::text, 'progress'::text]))),
  constraint renewal_quotes_discount_percent_check CHECK ((discount_percent = ANY (ARRAY[0, 15]))),
  constraint renewal_quotes_grade_check CHECK (((grade >= 9) AND (grade <= 12))),
  constraint renewal_quotes_months_check CHECK ((months = ANY (ARRAY[1, 3, 6, 12]))),
  constraint renewal_quotes_payable_price_check CHECK ((payable_price >= 0)),
  constraint renewal_quotes_pkey PRIMARY KEY (id),
  constraint renewal_quotes_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.renewal_quotes enable row level security;
create table private.sms_signup_attempts (
  event_id text not null,
  phone_key text not null,
  outcome text not null default 'reserved'::text,
  provider_code integer,
  elapsed_ms integer,
  created_at timestamp with time zone not null default now(),
  constraint sms_signup_attempts_phone_key_check CHECK ((phone_key ~ '^[0-9a-f]{64}$'::text)),
  constraint sms_signup_attempts_pkey PRIMARY KEY (event_id)
);
alter table private.sms_signup_attempts enable row level security;
create table private.sms_test_attempts (
  event_id text not null,
  created_at timestamp with time zone not null default now(),
  outcome text not null default 'reserved'::text,
  provider_code integer,
  elapsed_ms integer,
  constraint sms_test_attempts_pkey PRIMARY KEY (event_id)
);
alter table private.sms_test_attempts enable row level security;
create table private.student_account_block_events (
  id bigint not null,
  student_id uuid not null,
  actor_id uuid not null,
  event text not null,
  occurred_at timestamp with time zone not null default now(),
  operation_id uuid,
  outcome text not null default 'started'::text,
  constraint student_account_block_events_event_check CHECK ((event = ANY (ARRAY['block'::text, 'unblock'::text]))),
  constraint student_account_block_events_outcome_check CHECK ((outcome = ANY (ARRAY['started'::text, 'succeeded'::text, 'uncertain'::text]))),
  constraint student_account_block_events_pkey PRIMARY KEY (id)
);
alter table private.student_account_block_events enable row level security;
create table private.student_account_blocks (
  student_id uuid not null,
  blocked_at timestamp with time zone not null default now(),
  blocked_by uuid not null,
  state text not null default 'blocked'::text,
  operation_id uuid,
  auth_banned_until timestamp with time zone,
  constraint student_account_blocks_operation_id_key UNIQUE (operation_id),
  constraint student_account_blocks_pkey PRIMARY KEY (student_id),
  constraint student_account_blocks_state_check CHECK ((state = ANY (ARRAY['blocking'::text, 'blocked'::text, 'unblocking'::text, 'needs_review'::text]))),
  constraint student_account_blocks_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.student_account_blocks enable row level security;
create table private.student_login_challenges (
  id uuid not null,
  actor_id uuid not null,
  session_id uuid not null,
  email text not null,
  action text not null,
  phone text not null,
  target_id uuid,
  code_digest text not null,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null default (now() + '00:05:00'::interval),
  attempts integer not null default 0,
  state text not null default 'pending'::text,
  finished_at timestamp with time zone,
  constraint student_login_challenges_action_check CHECK ((action = ANY (ARRAY['create'::text, 'password'::text, 'confirm'::text, 'password_confirm'::text]))),
  constraint student_login_challenges_code_digest_check CHECK ((code_digest ~ '^[a-f0-9]{64}$'::text)),
  constraint student_login_challenges_phone_check CHECK ((phone ~ '^989[0-9]{9}$'::text)),
  constraint student_login_challenges_pkey PRIMARY KEY (id),
  constraint student_login_challenges_state_check CHECK ((state = ANY (ARRAY['pending'::text, 'running'::text, 'success'::text, 'failed'::text, 'unknown'::text]))),
  constraint student_login_challenges_target_id_fkey FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE SET NULL
);
alter table private.student_login_challenges enable row level security;
create table private.student_renewal_requests (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  quote_id uuid not null,
  receipt_path text not null,
  receipt_name text not null,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now(),
  reviewed_at timestamp with time zone,
  reviewed_by uuid,
  constraint student_renewal_requests_pkey PRIMARY KEY (id),
  constraint student_renewal_requests_quote_id_fkey FOREIGN KEY (quote_id) REFERENCES private.renewal_quotes(id),
  constraint student_renewal_requests_quote_id_key UNIQUE (quote_id),
  constraint student_renewal_requests_receipt_path_key UNIQUE (receipt_path),
  constraint student_renewal_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id),
  constraint student_renewal_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'reviewed'::text]))),
  constraint student_renewal_requests_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.student_renewal_requests enable row level security;
create table private.student_service_events (
  id bigint not null,
  student_id uuid not null,
  admin_id uuid not null,
  event_type text not null,
  previous_counselor_ids uuid[] not null default '{}'::uuid[],
  new_counselor_id uuid,
  occurred_at timestamp with time zone not null default now(),
  previous_course_type text,
  previous_course_duration_months smallint,
  new_course_type text,
  new_course_duration_months smallint,
  plan_review_plan_count integer,
  constraint student_service_events_event_type_check CHECK ((event_type = ANY (ARRAY['disabled'::text, 'resumed'::text, 'reassigned'::text, 'course_activated'::text, 'course_resumed'::text, 'course_changed'::text, 'plan_review_continued'::text]))),
  constraint student_service_events_pkey PRIMARY KEY (id),
  constraint student_service_events_plan_review_count_check CHECK (((plan_review_plan_count IS NULL) OR ((plan_review_plan_count >= 4) AND ((plan_review_plan_count % 4) = 0))))
);
create table private.study_budget_entries (
  id uuid not null default gen_random_uuid(),
  budget_id uuid not null,
  month_index smallint not null,
  kind text not null,
  title text,
  subject text not null,
  grade smallint not null,
  chapters text[] not null default '{}'::text[],
  done_chapters text[] not null default '{}'::text[],
  target_tests integer not null default 0,
  target_minutes integer not null default 0,
  sort_order smallint not null default 0,
  note text,
  course text,
  constraint study_budget_entries_budget_id_month_index_fkey FOREIGN KEY (budget_id, month_index) REFERENCES private.study_budget_months(budget_id, month_index) ON DELETE CASCADE,
  constraint study_budget_entries_done CHECK ((done_chapters <@ chapters)),
  constraint study_budget_entries_grade_check CHECK (((grade >= 9) AND (grade <= 12))),
  constraint study_budget_entries_note_length CHECK (((note IS NULL) OR (char_length(note) <= 500))),
  constraint study_budget_entries_course_check CHECK (course IS NULL OR (kind = 'subject' AND course = ANY (ARRAY['سالیانه شروع از مرداد','سالیانه شروع از مهر','بیگ بنگ','دوره CPR','فینیتو','نهایی','مینی سالیانه','مرور سریع']))),
  constraint study_budget_entries_kind_check CHECK ((kind = ANY (ARRAY['subject'::text, 'review'::text]))),
  constraint study_budget_entries_pkey PRIMARY KEY (id),
  constraint study_budget_entries_subject_check CHECK (((length(subject) >= 1) AND (length(subject) <= 100))),
  constraint study_budget_entries_target CHECK (((cardinality(chapters) > 0) OR (target_tests > 0) OR (target_minutes > 0))),
  constraint study_budget_entries_target_minutes_check CHECK (((target_minutes >= 0) AND (target_minutes <= 60000))),
  constraint study_budget_entries_target_tests_check CHECK (((target_tests >= 0) AND (target_tests <= 100000))),
  constraint study_budget_entries_title CHECK (((kind = 'review'::text) = ((title IS NOT NULL) AND ((length(btrim(title)) >= 1) AND (length(btrim(title)) <= 80)))))
);
alter table private.study_budget_entries enable row level security;
create table private.study_budget_months (
  budget_id uuid not null,
  month_index smallint not null,
  starts_on date not null,
  ends_on date not null,
  constraint study_budget_months_budget_id_fkey FOREIGN KEY (budget_id) REFERENCES private.study_budgets(id) ON DELETE CASCADE,
  constraint study_budget_months_month_index_check CHECK (((month_index >= 0) AND (month_index <= 15))),
  constraint study_budget_months_pkey PRIMARY KEY (budget_id, month_index),
  constraint study_budget_months_range CHECK (((ends_on >= starts_on) AND ((ends_on - starts_on) <= 31)))
);
alter table private.study_budget_months enable row level security;
create table private.study_budgets (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  counselor_id uuid not null,
  start_date date not null,
  end_date date not null,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  superseded_at timestamp with time zone,
  constraint study_budgets_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id),
  constraint study_budgets_pkey PRIMARY KEY (id),
  constraint study_budgets_range CHECK (((end_date > start_date) AND ((end_date - start_date) <= 450))),
  constraint study_budgets_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.study_budgets enable row level security;
create table private.super_admins (
  user_id uuid not null,
  created_at timestamp with time zone not null default now(),
  constraint super_admins_pkey PRIMARY KEY (user_id),
  constraint super_admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table private.super_admins enable row level security;
create table private.support_live_config (
  id boolean not null default true,
  topic text not null default ('nova-inbox:'::text || (gen_random_uuid())::text),
  constraint support_live_config_id_check CHECK (id),
  constraint support_live_config_pkey PRIMARY KEY (id)
);
alter table private.support_live_config enable row level security;
create table private.support_messages (
  id bigint not null,
  thread_id uuid not null,
  sender text not null,
  body text not null,
  agent_id uuid,
  created_at timestamp with time zone not null default clock_timestamp(),
  constraint support_messages_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint support_messages_body_check CHECK (((char_length(body) >= 1) AND (char_length(body) <= 2000))),
  constraint support_messages_pkey PRIMARY KEY (id),
  constraint support_messages_sender_check CHECK ((sender = ANY (ARRAY['visitor'::text, 'support'::text]))),
  constraint support_messages_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES private.support_threads(id)
);
alter table private.support_messages enable row level security;
create table private.support_threads (
  id uuid not null default gen_random_uuid(),
  token_hash text not null,
  user_id uuid,
  unanswered boolean not null default true,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint support_threads_pkey PRIMARY KEY (id),
  constraint support_threads_token_hash_key UNIQUE (token_hash)
);
alter table private.support_threads enable row level security;
create table public.consultation_requests (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  counselor_id uuid,
  topic text not null,
  description text not null,
  status consultation_status not null default 'pending'::consultation_status,
  requested_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint consultation_requests_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint consultation_requests_description_check CHECK (((char_length(description) >= 10) AND (char_length(description) <= 3000))),
  constraint consultation_requests_pkey PRIMARY KEY (id),
  constraint consultation_requests_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint consultation_requests_topic_check CHECK (((char_length(topic) >= 3) AND (char_length(topic) <= 160))),
  constraint counselor_differs_from_student CHECK (((counselor_id IS NULL) OR (counselor_id <> student_id)))
);
alter table public.consultation_requests enable row level security;
create table public.content_submissions (
  id uuid not null default gen_random_uuid(),
  kind text not null,
  content_id uuid not null,
  author_id uuid not null,
  payload jsonb not null,
  state text not null default 'draft'::text,
  version integer not null default 1,
  rejection_reason text,
  reviewer_id uuid,
  submitted_at timestamp with time zone,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint content_submissions_author_id_fkey FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint content_submissions_check CHECK (((state <> 'rejected'::text) OR ((char_length(rejection_reason) >= 5) AND (char_length(rejection_reason) <= 2000)))),
  constraint content_submissions_kind_check CHECK ((kind = ANY (ARRAY['resources'::text, 'news'::text, 'podcasts'::text]))),
  constraint content_submissions_kind_content_id_key UNIQUE (kind, content_id),
  constraint content_submissions_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
  constraint content_submissions_pkey PRIMARY KEY (id),
  constraint content_submissions_reviewer_id_fkey FOREIGN KEY (reviewer_id) REFERENCES profiles(id),
  constraint content_submissions_state_check CHECK ((state = ANY (ARRAY['draft'::text, 'pending'::text, 'rejected'::text, 'published'::text]))),
  constraint content_submissions_version_check CHECK ((version > 0))
);
alter table public.content_submissions enable row level security;
create table public.counselor_profiles (
  user_id uuid not null,
  headline text,
  specialty text,
  experience_years smallint not null default 0,
  approval_status approval_status not null default 'pending'::approval_status,
  is_accepting boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint counselor_profiles_experience_years_check CHECK ((experience_years >= 0)),
  constraint counselor_profiles_pkey PRIMARY KEY (user_id),
  constraint counselor_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.counselor_profiles enable row level security;
create table public.counselor_students (
  id uuid not null default gen_random_uuid(),
  counselor_id uuid not null,
  student_id uuid not null,
  created_at timestamp with time zone not null default now(),
  constraint counselor_student_are_different CHECK ((counselor_id <> student_id)),
  constraint counselor_students_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint counselor_students_counselor_id_student_id_key UNIQUE (counselor_id, student_id),
  constraint counselor_students_pkey PRIMARY KEY (id),
  constraint counselor_students_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.counselor_students enable row level security;
create table public.exam_attempts (
  id uuid not null default gen_random_uuid(),
  exam_id uuid not null,
  student_id uuid not null,
  answers jsonb,
  answer_pdf_url text,
  score numeric(6,2),
  correct_answers smallint,
  total_questions smallint,
  submitted_at timestamp with time zone not null default now(),
  incorrect_answers smallint default 0,
  unanswered_count smallint default 0,
  constraint exam_attempts_correct_answers_check CHECK ((correct_answers >= 0)),
  constraint exam_attempts_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_attempts_exam_id_student_id_key UNIQUE (exam_id, student_id),
  constraint exam_attempts_pkey PRIMARY KEY (id),
  constraint exam_attempts_score_check CHECK (((score >= '-33.34'::numeric) AND (score <= (100)::numeric))),
  constraint exam_attempts_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint exam_attempts_total_questions_check CHECK ((total_questions >= 0))
);
alter table public.exam_attempts enable row level security;
create table public.exam_booklets (
  id uuid not null default gen_random_uuid(),
  exam_id uuid not null,
  title text not null,
  pdf_url text not null,
  question_count smallint not null,
  start_question_number smallint not null,
  end_question_number smallint not null,
  duration_minutes smallint not null,
  sort_order smallint not null default 0,
  key_answers jsonb not null default '{}'::jsonb,
  created_at timestamp with time zone not null default now(),
  subject_ranges jsonb not null default '[]'::jsonb,
  explanation_pdf_url text,
  constraint exam_booklets_check CHECK ((end_question_number >= start_question_number)),
  constraint exam_booklets_duration_minutes_check CHECK (((duration_minutes >= 1) AND (duration_minutes <= 360))),
  constraint exam_booklets_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_booklets_explanation_pdf_url_check CHECK (((explanation_pdf_url IS NULL) OR ((length(explanation_pdf_url) >= 9) AND (length(explanation_pdf_url) <= 2048) AND ("left"(explanation_pdf_url, 8) = 'https://'::text)))),
  constraint exam_booklets_pkey PRIMARY KEY (id),
  constraint exam_booklets_question_count_check CHECK (((question_count >= 1) AND (question_count <= 200))),
  constraint exam_booklets_sort_order_check CHECK ((sort_order >= 0)),
  constraint exam_booklets_start_question_number_check CHECK ((start_question_number >= 1)),
  constraint exam_booklets_subject_ranges_check CHECK ((jsonb_typeof(subject_ranges) = 'array'::text)),
  constraint exam_booklets_title_check CHECK (((char_length(TRIM(BOTH FROM title)) >= 1) AND (char_length(TRIM(BOTH FROM title)) <= 160)))
);
alter table public.exam_booklets enable row level security;
create table public.exam_extensions (
  id uuid not null default gen_random_uuid(),
  exam_id uuid not null,
  student_id uuid not null,
  counselor_id uuid not null,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone not null,
  generation integer not null default 1,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint exam_extensions_check CHECK ((ends_at > starts_at)),
  constraint exam_extensions_check1 CHECK ((((ends_at AT TIME ZONE 'Asia/Tehran'::text))::date = ((starts_at AT TIME ZONE 'Asia/Tehran'::text))::date)),
  constraint exam_extensions_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint exam_extensions_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_extensions_exam_id_student_id_key UNIQUE (exam_id, student_id),
  constraint exam_extensions_generation_check CHECK ((generation > 0)),
  constraint exam_extensions_pkey PRIMARY KEY (id),
  constraint exam_extensions_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.exam_extensions enable row level security;
create table public.exam_questions (
  id uuid not null default gen_random_uuid(),
  exam_id uuid not null,
  prompt text not null,
  options jsonb not null,
  correct_option smallint not null,
  sort_order smallint not null default 0,
  created_at timestamp with time zone not null default now(),
  constraint exam_questions_correct_option_check CHECK (((correct_option >= 0) AND (correct_option <= 5))),
  constraint exam_questions_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_questions_options_check CHECK (((jsonb_typeof(options) = 'array'::text) AND ((jsonb_array_length(options) >= 2) AND (jsonb_array_length(options) <= 6)))),
  constraint exam_questions_pkey PRIMARY KEY (id),
  constraint exam_questions_prompt_check CHECK (((char_length(prompt) >= 1) AND (char_length(prompt) <= 1000))),
  constraint exam_questions_sort_order_check CHECK ((sort_order >= 0))
);
alter table public.exam_questions enable row level security;
create table public.exam_sessions (
  exam_id uuid not null,
  student_id uuid not null,
  started_at timestamp with time zone not null,
  expires_at timestamp with time zone not null,
  current_booklet_index integer not null default 0,
  booklet_started_at timestamp with time zone not null,
  answers jsonb not null default '{}'::jsonb,
  updated_at timestamp with time zone not null default now(),
  extension_id uuid,
  extension_generation integer,
  constraint exam_sessions_answers_check CHECK ((jsonb_typeof(answers) = 'object'::text)),
  constraint exam_sessions_check CHECK (((expires_at > started_at) AND (booklet_started_at >= started_at) AND (booklet_started_at <= expires_at))),
  constraint exam_sessions_current_booklet_index_check CHECK ((current_booklet_index >= 0)),
  constraint exam_sessions_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_sessions_extension_id_fkey FOREIGN KEY (extension_id) REFERENCES exam_extensions(id) ON DELETE SET NULL,
  constraint exam_sessions_pkey PRIMARY KEY (exam_id, student_id),
  constraint exam_sessions_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.exam_sessions enable row level security;
create table public.exam_students (
  exam_id uuid not null,
  student_id uuid not null,
  constraint exam_students_exam_id_fkey FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE,
  constraint exam_students_pkey PRIMARY KEY (exam_id, student_id),
  constraint exam_students_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.exam_students enable row level security;
create table public.exams (
  id uuid not null default gen_random_uuid(),
  counselor_id uuid not null,
  title text not null,
  description text,
  mode exam_mode not null default 'booklet'::exam_mode,
  audience exam_audience not null default 'own_students'::exam_audience,
  question_pdf_url text,
  status content_status not null default 'draft'::content_status,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  starts_at timestamp with time zone not null default (now() + '1 day'::interval),
  duration_minutes smallint not null default 60,
  exam_field text,
  start_window_ends_at timestamp with time zone,
  explicit_students boolean not null default false,
  template_version text,
  archive_subject text,
  archive_chapter text,
  archive_level text,
  archive_topics text[] not null default '{}'::text[],
  archive_note text,
  constraint exams_archive_extra_check CHECK ((((archive_level IS NULL) OR (archive_level = ANY (ARRAY['آسان'::text, 'متوسط'::text, 'سخت'::text]))) AND (cardinality(archive_topics) <= 40) AND ((archive_note IS NULL) OR ((char_length(archive_note) >= 1) AND (char_length(archive_note) <= 3000))))),
  constraint exams_archive_tags_check CHECK ((((archive_subject IS NULL) OR ((char_length(archive_subject) >= 1) AND (char_length(archive_subject) <= 120))) AND ((archive_chapter IS NULL) OR ((char_length(archive_chapter) >= 1) AND (char_length(archive_chapter) <= 160))))),
  constraint exams_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint exams_description_check CHECK ((char_length(description) <= 3000)),
  constraint exams_duration_minutes_check CHECK ((((mode = 'booklet'::exam_mode) AND ((duration_minutes >= 1) AND (duration_minutes <= 600))) OR ((mode <> 'booklet'::exam_mode) AND ((duration_minutes >= 5) AND (duration_minutes <= 360))))),
  constraint exams_exam_field_check CHECK (((exam_field IS NULL) OR (exam_field = ANY (ARRAY['mathematics'::text, 'experimental_sciences'::text, 'humanities'::text, 'arts'::text, 'foreign_languages'::text])))),
  constraint exams_floating_window_check CHECK (((start_window_ends_at IS NULL) OR ((mode = 'booklet'::exam_mode) AND (start_window_ends_at > starts_at) AND (((start_window_ends_at AT TIME ZONE 'Asia/Tehran'::text))::date = ((starts_at AT TIME ZONE 'Asia/Tehran'::text))::date)))),
  constraint exams_pkey PRIMARY KEY (id),
  constraint exams_title_check CHECK (((char_length(title) >= 3) AND (char_length(title) <= 160)))
);
alter table public.exams enable row level security;
create table public.google_sheet_export_tokens (
  id uuid not null default gen_random_uuid(),
  token_hash text not null,
  issued_by uuid not null,
  subject_id uuid not null,
  scope text not null,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null default (now() + '90 days'::interval),
  revoked_at timestamp with time zone,
  spreadsheet_id text,
  constraint google_sheet_export_tokens_issued_by_fkey FOREIGN KEY (issued_by) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint google_sheet_export_tokens_pkey PRIMARY KEY (id),
  constraint google_sheet_export_tokens_scope_check CHECK ((scope = ANY (ARRAY['admin'::text, 'counselor'::text]))),
  constraint google_sheet_export_tokens_spreadsheet_id_check CHECK (((spreadsheet_id IS NULL) OR (spreadsheet_id ~ '^[A-Za-z0-9_-]{20,200}$'::text))),
  constraint google_sheet_export_tokens_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint google_sheet_export_tokens_token_hash_check CHECK ((token_hash ~ '^[a-f0-9]{64}$'::text)),
  constraint google_sheet_export_tokens_token_hash_key UNIQUE (token_hash)
);
alter table public.google_sheet_export_tokens enable row level security;
create table public.konkur_news (
  id uuid not null default gen_random_uuid(),
  author_id uuid,
  title text not null,
  summary text,
  body text not null,
  source_name text not null,
  source_url text not null,
  source_published_at date not null,
  status content_status not null default 'draft'::content_status,
  published_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint konkur_news_author_id_fkey FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint konkur_news_body_check CHECK ((char_length(body) <= 500000)),
  constraint konkur_news_pkey PRIMARY KEY (id),
  constraint konkur_news_source_name_check CHECK (((char_length(source_name) >= 2) AND (char_length(source_name) <= 120))),
  constraint konkur_news_source_url_check CHECK (((char_length(source_url) <= 2048) AND (source_url ~ '^https?://[^[:space:]]+$'::text))),
  constraint konkur_news_summary_check CHECK ((char_length(summary) <= 400)),
  constraint konkur_news_title_check CHECK (((char_length(title) >= 3) AND (char_length(title) <= 160))),
  constraint news_publication_time CHECK ((((status = 'published'::content_status) AND (published_at IS NOT NULL)) OR ((status <> 'published'::content_status) AND (published_at IS NULL))))
);
alter table public.konkur_news enable row level security;
create table public.podcasts (
  id uuid not null default gen_random_uuid(),
  author_id uuid,
  title text not null,
  summary text,
  body text not null,
  resource_type resource_type not null default 'konkur'::resource_type,
  subject text,
  grade integer,
  audio_url text,
  audio_seconds integer,
  is_sample boolean not null default false,
  status content_status not null default 'draft'::content_status,
  published_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint podcast_duration_has_audio CHECK (((audio_seconds IS NULL) OR (audio_url IS NOT NULL))),
  constraint podcast_publication_time CHECK ((((status = 'published'::content_status) AND (published_at IS NOT NULL) AND (audio_url IS NOT NULL)) OR ((status <> 'published'::content_status) AND (published_at IS NULL)))),
  constraint podcasts_audio_seconds_check CHECK (((audio_seconds >= 1) AND (audio_seconds <= 10800))),
  constraint podcasts_audio_url_check CHECK (((char_length(audio_url) <= 2048) AND ((audio_url ~ '^https://[^[:space:]]+$'::text) OR (audio_url = ANY (ARRAY['/podcasts/audio/planning'::text, '/podcasts/audio/focus'::text, '/podcasts/audio/review'::text]))))),
  constraint podcasts_author_id_fkey FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint podcasts_body_check CHECK ((char_length(body) <= 500000)),
  constraint podcasts_grade_check CHECK ((grade = ANY (ARRAY[10, 11, 12]))),
  constraint podcasts_pkey PRIMARY KEY (id),
  constraint podcasts_subject_check CHECK ((char_length(subject) <= 100)),
  constraint podcasts_summary_check CHECK ((char_length(summary) <= 400)),
  constraint podcasts_title_check CHECK (((char_length(title) >= 3) AND (char_length(title) <= 160)))
);
alter table public.podcasts enable row level security;
create table public.profiles (
  id uuid not null,
  full_name text not null default ''::text,
  phone text,
  grade smallint,
  role app_role not null default 'student'::app_role,
  avatar_url text,
  bio text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  study_field study_field,
  registration_status text not null default 'incomplete'::text,
  service_course_type text,
  service_course_duration_months smallint,
  constraint profiles_bio_check CHECK ((char_length(bio) <= 1000)),
  constraint profiles_grade_check CHECK (((grade >= 9) AND (grade <= 12))),
  constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE,
  constraint profiles_pkey PRIMARY KEY (id),
  constraint profiles_registration_status_check CHECK ((registration_status = ANY (ARRAY['incomplete'::text, 'pending'::text, 'active'::text, 'disabled'::text]))),
  constraint profiles_service_course_pair_check CHECK ((((service_course_type IS NULL) AND (service_course_duration_months IS NULL)) OR ((service_course_type = ANY (ARRAY['base'::text, 'progress'::text])) AND (service_course_duration_months = ANY (ARRAY[1, 3, 6, 12])))))
);
alter table public.profiles enable row level security;
create table public.resources (
  id uuid not null default gen_random_uuid(),
  author_id uuid not null,
  title text not null,
  summary text,
  body text not null,
  resource_type resource_type not null,
  grade smallint,
  subject text,
  status content_status not null default 'draft'::content_status,
  published_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint resources_author_id_fkey FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint resources_grade_check CHECK (((grade >= 10) AND (grade <= 12))),
  constraint resources_pkey PRIMARY KEY (id),
  constraint resources_title_check CHECK (((char_length(title) >= 3) AND (char_length(title) <= 160)))
);
alter table public.resources enable row level security;
create table public.school_subjects (
  study_field study_field not null,
  grade smallint not null,
  subject text not null,
  constraint school_subjects_grade_check CHECK ((grade = ANY (ARRAY[9, 10, 11, 12]))),
  constraint school_subjects_pkey PRIMARY KEY (study_field, grade, subject)
);
alter table public.school_subjects enable row level security;
create table public.student_account_details (
  student_id uuid not null,
  full_name text not null,
  phone text,
  telegram_id text,
  grade smallint not null,
  study_field study_field,
  province text not null,
  city text not null,
  additional_notes text not null default ''::text,
  updated_at timestamp with time zone not null default now(),
  constraint student_account_details_additional_notes_check CHECK ((char_length(additional_notes) <= 2000)),
  constraint student_account_details_city_check CHECK (((char_length(btrim(city)) >= 2) AND (char_length(btrim(city)) <= 60))),
  constraint student_account_details_full_name_check CHECK (((char_length(btrim(full_name)) >= 3) AND (char_length(btrim(full_name)) <= 121) AND (POSITION((' '::text) IN (btrim(full_name))) > 0))),
  constraint student_account_details_grade_check CHECK ((grade = ANY (ARRAY[9, 10, 11, 12]))),
  constraint student_account_details_grade_field_check CHECK ((((grade = 9) AND (study_field IS NULL)) OR ((grade = ANY (ARRAY[10, 11, 12])) AND (study_field IS NOT NULL)))),
  constraint student_account_details_phone_check CHECK ((phone ~ '^09[0-9]{9}$'::text)),
  constraint student_account_details_pkey PRIMARY KEY (student_id),
  constraint student_account_details_province_check CHECK (((char_length(btrim(province)) >= 2) AND (char_length(btrim(province)) <= 60))),
  constraint student_account_details_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint student_account_details_telegram_id_check CHECK ((telegram_id ~ '^[A-Za-z][A-Za-z0-9_]{4,31}$'::text))
);
alter table public.student_account_details enable row level security;
create table public.student_daily_notes (
  student_id uuid not null,
  day date not null,
  note text not null,
  updated_at timestamp with time zone not null default now(),
  constraint student_daily_notes_note_check CHECK (((char_length(note) >= 1) AND (char_length(note) <= 2000))),
  constraint student_daily_notes_pkey PRIMARY KEY (student_id, day),
  constraint student_daily_notes_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.student_daily_notes enable row level security;
create table public.student_manual_activations (
  id uuid not null default gen_random_uuid(),
  student_id uuid not null,
  activated_by uuid,
  counselor_id uuid,
  previous_status text not null,
  activated_at timestamp with time zone not null default now(),
  constraint student_manual_activations_activated_by_fkey FOREIGN KEY (activated_by) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint student_manual_activations_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint student_manual_activations_pkey PRIMARY KEY (id),
  constraint student_manual_activations_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.student_manual_activations enable row level security;
create table public.student_registrations (
  student_id uuid not null,
  first_name text,
  last_name text,
  phone text,
  telegram_id text,
  grade smallint not null,
  study_field study_field,
  province text not null,
  city text not null,
  receipt_path text not null,
  receipt_name text not null,
  submitted_at timestamp with time zone not null default now(),
  approved_at timestamp with time zone,
  approved_by uuid,
  full_name text not null,
  course_type text,
  course_duration_months smallint,
  additional_notes text not null default ''::text,
  constraint registration_course_selection_check CHECK ((((course_type IS NULL) AND (course_duration_months IS NULL)) OR ((course_type IS NOT NULL) AND (course_duration_months IS NOT NULL) AND (course_type = ANY (ARRAY['with_exam'::text, 'with_support'::text, 'simple_consultant'::text, 'base'::text, 'vip'::text, 'progress'::text, 'cip'::text])) AND (course_duration_months = ANY (ARRAY[1, 3, 6, 12]))))),
  constraint registration_full_name_check CHECK (((char_length(btrim(full_name)) >= 3) AND (char_length(btrim(full_name)) <= 121))),
  constraint registration_notes_length_check CHECK ((char_length(additional_notes) <= 2000)),
  constraint student_registrations_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES profiles(id) ON DELETE SET NULL,
  constraint student_registrations_city_check CHECK (((char_length(btrim(city)) >= 2) AND (char_length(btrim(city)) <= 60))),
  constraint student_registrations_first_name_check CHECK (((char_length(btrim(first_name)) >= 2) AND (char_length(btrim(first_name)) <= 50))),
  constraint student_registrations_grade_check CHECK ((grade = ANY (ARRAY[9, 10, 11, 12]))),
  constraint student_registrations_last_name_check CHECK (((char_length(btrim(last_name)) >= 2) AND (char_length(btrim(last_name)) <= 70))),
  constraint student_registrations_phone_check CHECK ((phone ~ '^09[0-9]{9}$'::text)),
  constraint student_registrations_pkey PRIMARY KEY (student_id),
  constraint student_registrations_province_check CHECK (((char_length(btrim(province)) >= 2) AND (char_length(btrim(province)) <= 60))),
  constraint student_registrations_receipt_name_check CHECK (((char_length(receipt_name) >= 1) AND (char_length(receipt_name) <= 150))),
  constraint student_registrations_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint student_registrations_study_field_check CHECK ((((grade = 9) AND (study_field IS NULL)) OR ((grade = ANY (ARRAY[10, 11, 12])) AND (study_field IS NOT NULL) AND ((study_field)::text = ANY (ARRAY['mathematics'::text, 'experimental_sciences'::text, 'humanities'::text, 'arts'::text, 'foreign_languages'::text]))))),
  constraint student_registrations_telegram_id_check CHECK ((telegram_id ~ '^[A-Za-z][A-Za-z0-9_]{4,31}$'::text))
);
alter table public.student_registrations enable row level security;
create table public.weekly_plan_item_completions (
  item_id uuid not null,
  student_id uuid not null,
  completed_at timestamp with time zone not null default now(),
  completed_test_count smallint,
  checked_at timestamp with time zone not null default now(),
  completed_minutes smallint,
  test_duration_recorded boolean not null default false,
  constraint weekly_plan_completion_minutes_check CHECK (((completed_minutes >= 1) AND (completed_minutes <= 1440))),
  constraint weekly_plan_item_completions_completed_test_count_check CHECK (((completed_test_count >= 1) AND (completed_test_count <= 5000))),
  constraint weekly_plan_item_completions_item_id_fkey FOREIGN KEY (item_id) REFERENCES weekly_plan_items(id) ON DELETE CASCADE,
  constraint weekly_plan_item_completions_pkey PRIMARY KEY (item_id),
  constraint weekly_plan_item_completions_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);
alter table public.weekly_plan_item_completions enable row level security;
create table public.weekly_plan_items (
  id uuid not null default gen_random_uuid(),
  plan_id uuid not null,
  day_of_week smallint not null,
  start_time time without time zone,
  duration_minutes smallint not null,
  subject text not null,
  chapter text,
  activity_type study_activity_type not null,
  details text,
  sort_order smallint not null default 0,
  created_at timestamp with time zone not null default now(),
  target_test_count smallint,
  source_grade smallint,
  preparation_track text not null default 'konkur'::text,
  exam_year smallint,
  linked_exam_id uuid,
  recommended_publisher text,
  constraint external_simulation_provider_check CHECK ((((activity_type)::text <> 'external_simulation_exam'::text) OR (("left"(subject, char_length('آزمون شبیه‌ساز · '::text)) = 'آزمون شبیه‌ساز · '::text) AND ((char_length(SUBSTRING(subject FROM (char_length('آزمون شبیه‌ساز · '::text) + 1))) >= 2) AND (char_length(SUBSTRING(subject FROM (char_length('آزمون شبیه‌ساز · '::text) + 1))) <= 60)) AND (SUBSTRING(subject FROM (char_length('آزمون شبیه‌ساز · '::text) + 1)) = btrim(SUBSTRING(subject FROM (char_length('آزمون شبیه‌ساز · '::text) + 1)))) AND (subject !~ '[[:cntrl:]]'::text) AND (chapter IS NULL) AND (target_test_count IS NULL) AND (source_grade IS NULL) AND (preparation_track = 'konkur'::text) AND (exam_year IS NULL) AND (recommended_publisher IS NULL)))),
  constraint makeup_plan_box_shape CHECK ((((activity_type)::text <> 'makeup'::text) OR ((subject = 'باکس جبرانی'::text) AND (chapter IS NULL) AND (source_grade IS NULL) AND (preparation_track = 'konkur'::text) AND (exam_year IS NULL) AND (target_test_count IS NULL) AND (recommended_publisher IS NULL) AND (linked_exam_id IS NULL)))),
  constraint school_metadata_check CHECK ((((preparation_track = 'konkur'::text) AND (exam_year IS NULL)) OR ((preparation_track = 'final_exam'::text) AND (source_grade IS NOT NULL) AND (source_grade = ANY (ARRAY[9, 10, 11, 12])) AND ((exam_year IS NULL) OR ((source_grade = ANY (ARRAY[10, 11, 12])) AND (exam_year = 1406)))))),
  constraint weekly_plan_item_publisher_check CHECK (((recommended_publisher IS NULL) OR ((char_length(recommended_publisher) >= 1) AND (char_length(recommended_publisher) <= 80) AND (recommended_publisher = btrim(recommended_publisher)) AND (recommended_publisher !~ '[[:cntrl:]]'::text) AND (preparation_track = 'konkur'::text) AND ((activity_type)::text = ANY (ARRAY['lesson'::text, 'practice_tests'::text, 'review'::text, 'homework'::text]))))),
  constraint weekly_plan_items_chapter_check CHECK ((char_length(chapter) <= 160)),
  constraint weekly_plan_items_day_of_week_check CHECK (((day_of_week >= 0) AND (day_of_week <= 6))),
  constraint weekly_plan_items_details_check CHECK ((char_length(details) <= 500)),
  constraint weekly_plan_items_duration_minutes_check CHECK (((duration_minutes >= 15) AND (duration_minutes <= 720))),
  constraint weekly_plan_items_linked_exam_id_fkey FOREIGN KEY (linked_exam_id) REFERENCES exams(id) ON DELETE SET NULL,
  constraint weekly_plan_items_pkey PRIMARY KEY (id),
  constraint weekly_plan_items_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES weekly_plans(id) ON DELETE CASCADE,
  constraint weekly_plan_items_preparation_track_check CHECK ((preparation_track = ANY (ARRAY['konkur'::text, 'final_exam'::text]))),
  constraint weekly_plan_items_sort_order_check CHECK ((sort_order >= 0)),
  constraint weekly_plan_items_source_grade_check CHECK ((source_grade = ANY (ARRAY[9, 10, 11, 12]))),
  constraint weekly_plan_items_subject_check CHECK (((char_length(subject) >= 1) AND (char_length(subject) <= 100))),
  constraint weekly_plan_items_target_test_count_check CHECK (((target_test_count >= 1) AND (target_test_count <= 5000)))
);
alter table public.weekly_plan_items enable row level security;
create table public.weekly_plan_routine_completions (
  plan_id uuid not null,
  student_id uuid not null,
  day_of_week smallint not null,
  slot smallint not null,
  subject text not null,
  details text not null,
  checked_at timestamp with time zone not null default now(),
  constraint weekly_plan_routine_completions_day_of_week_check CHECK (((day_of_week >= 0) AND (day_of_week <= 6))),
  constraint weekly_plan_routine_completions_pkey PRIMARY KEY (plan_id, day_of_week, slot),
  constraint weekly_plan_routine_completions_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES weekly_plans(id) ON DELETE RESTRICT,
  constraint weekly_plan_routine_completions_slot_check CHECK ((slot = ANY (ARRAY[1, 2]))),
  constraint weekly_plan_routine_completions_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE RESTRICT
);
alter table public.weekly_plan_routine_completions enable row level security;
create table public.weekly_plans (
  id uuid not null default gen_random_uuid(),
  counselor_id uuid not null,
  student_id uuid not null,
  week_start date not null,
  title text not null default 'برنامه هفتگی'::text,
  notes text,
  status content_status not null default 'draft'::content_status,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  routines jsonb not null default '[]'::jsonb,
  constraint weekly_plans_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES profiles(id) ON DELETE RESTRICT,
  constraint weekly_plans_counselor_id_student_id_week_start_key UNIQUE (counselor_id, student_id, week_start),
  constraint weekly_plans_notes_check CHECK ((char_length(notes) <= 2000)),
  constraint weekly_plans_pkey PRIMARY KEY (id),
  constraint weekly_plans_routines_shape CHECK (((jsonb_typeof(routines) = 'array'::text) AND (jsonb_array_length(routines) <= 7))),
  constraint weekly_plans_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE,
  constraint weekly_plans_title_check CHECK (((char_length(title) >= 2) AND (char_length(title) <= 120)))
);
alter table public.weekly_plans enable row level security;

-- ===== VIEWS =====

-- ===== INDEXES =====
CREATE INDEX biology_order_status ON private.biology_orders USING btree (status, created_at);
CREATE INDEX consultation_counselor_idx ON public.consultation_requests USING btree (counselor_id, requested_at DESC);
CREATE INDEX consultation_student_idx ON public.consultation_requests USING btree (student_id, requested_at DESC);
CREATE INDEX content_submissions_author ON public.content_submissions USING btree (author_id, kind, updated_at DESC);
CREATE INDEX content_submissions_queue ON public.content_submissions USING btree (state, updated_at DESC);
CREATE INDEX counselor_students_counselor_idx ON public.counselor_students USING btree (counselor_id, created_at DESC);
CREATE INDEX counselor_students_student_idx ON public.counselor_students USING btree (student_id, created_at DESC);
CREATE INDEX exam_attempts_exam_idx ON public.exam_attempts USING btree (exam_id, submitted_at DESC);
CREATE INDEX exam_attempts_student_idx ON public.exam_attempts USING btree (student_id, submitted_at DESC);
CREATE INDEX exam_booklets_exam_idx ON public.exam_booklets USING btree (exam_id, sort_order);
CREATE INDEX exam_extensions_exam_idx ON public.exam_extensions USING btree (exam_id, starts_at);
CREATE INDEX exam_extensions_student_idx ON public.exam_extensions USING btree (student_id, starts_at);
CREATE INDEX exam_questions_exam_idx ON public.exam_questions USING btree (exam_id, sort_order);
CREATE INDEX exam_students_student_idx ON public.exam_students USING btree (student_id, exam_id);
CREATE INDEX exams_counselor_idx ON public.exams USING btree (counselor_id, created_at DESC);
CREATE INDEX exams_starts_at_idx ON public.exams USING btree (status, starts_at);
CREATE INDEX exams_status_idx ON public.exams USING btree (status, created_at DESC);
CREATE INDEX konkur_news_author_idx ON public.konkur_news USING btree (author_id, updated_at DESC);
CREATE INDEX konkur_news_published_idx ON public.konkur_news USING btree (source_published_at DESC, published_at DESC, id DESC) WHERE (status = 'published'::content_status);
CREATE INDEX password_recovery_actor_time ON private.password_recovery_requests USING btree (actor_id, created_at DESC);
CREATE INDEX password_recovery_target_time ON private.password_recovery_requests USING btree (target_id, created_at DESC);
CREATE INDEX planner_first_item_ticks_student ON private.planner_first_item_ticks USING btree (student_id);
CREATE INDEX planner_presets_owner_kind ON private.planner_personal_presets USING btree (counselor_id, kind, pinned DESC, updated_at DESC, id);
CREATE INDEX planner_review_history_student_date ON private.planner_review_history USING btree (student_id, due_date);
CREATE INDEX planner_review_v2_completions_student ON private.planner_review_v2_completions USING btree (student_id);
CREATE INDEX planner_spaced_reviews_student_due ON private.planner_spaced_reviews USING btree (student_id, due_date) WHERE (cancelled_at IS NULL);
CREATE INDEX planner_topic_bank_lookup ON private.planner_topic_bank USING btree (edition, study_field, grade, preparation_track, subject, chapter, "position", id);
CREATE INDEX podcasts_author_idx ON public.podcasts USING btree (author_id, updated_at DESC);
CREATE INDEX podcasts_public_idx ON public.podcasts USING btree (published_at DESC, id DESC) WHERE (status = 'published'::content_status);
CREATE INDEX resources_author_idx ON public.resources USING btree (author_id);
CREATE INDEX resources_status_published_idx ON public.resources USING btree (status, published_at DESC);
CREATE INDEX sms_signup_by_phone ON private.sms_signup_attempts USING btree (phone_key, created_at);
CREATE INDEX sms_signup_by_time ON private.sms_signup_attempts USING btree (created_at);
CREATE INDEX student_login_challenges_actor_created ON private.student_login_challenges USING btree (actor_id, created_at DESC);
CREATE INDEX student_login_challenges_running_target ON private.student_login_challenges USING btree (target_id, expires_at) WHERE (state = ANY (ARRAY['running'::text, 'unknown'::text]));
CREATE INDEX student_renewal_pending ON private.student_renewal_requests USING btree (created_at) WHERE (status = 'pending'::text);
CREATE INDEX study_budget_entries_budget ON private.study_budget_entries USING btree (budget_id, month_index, sort_order);
CREATE INDEX support_messages_thread_id_id_idx ON private.support_messages USING btree (thread_id, id);
CREATE INDEX support_messages_visitor_rate ON private.support_messages USING btree (thread_id, sender, created_at);
CREATE INDEX support_threads_creation_rate ON private.support_threads USING btree (created_at);
CREATE INDEX support_threads_unanswered_updated_at_idx ON private.support_threads USING btree (unanswered, updated_at DESC);
CREATE INDEX weekly_plan_completions_checked_idx ON public.weekly_plan_item_completions USING btree (student_id, checked_at DESC);
CREATE INDEX weekly_plan_completions_student_idx ON public.weekly_plan_item_completions USING btree (student_id, completed_at DESC);
CREATE INDEX weekly_plan_items_linked_exam_idx ON public.weekly_plan_items USING btree (linked_exam_id) WHERE (linked_exam_id IS NOT NULL);
CREATE INDEX weekly_plan_items_plan_idx ON public.weekly_plan_items USING btree (plan_id, day_of_week, sort_order);
CREATE INDEX weekly_plan_routine_completions_student_idx ON public.weekly_plan_routine_completions USING btree (student_id, plan_id, day_of_week, slot);
CREATE INDEX weekly_plans_counselor_idx ON public.weekly_plans USING btree (counselor_id, week_start DESC);
CREATE INDEX weekly_plans_student_idx ON public.weekly_plans USING btree (student_id, week_start DESC);
CREATE UNIQUE INDEX biology_one_active_order ON private.biology_orders USING btree (student_id) WHERE (status = ANY (ARRAY['reserved'::text, 'pending'::text]));
CREATE UNIQUE INDEX biology_one_entitlement ON private.biology_orders USING btree (student_id, note_id) WHERE (status = 'approved'::text);
CREATE UNIQUE INDEX student_renewal_one_pending ON private.student_renewal_requests USING btree (student_id) WHERE (status = 'pending'::text);
CREATE UNIQUE INDEX study_budgets_one_active ON private.study_budgets USING btree (student_id) WHERE (superseded_at IS NULL);

-- ===== FUNCTIONS =====
CREATE OR REPLACE FUNCTION private.assert_floating_exam_student(target_exam_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role
 or not exists(select 1 from public.profiles where id = (select auth.uid()) and registration_status = 'active')
 or not exists(
   select 1 from public.exams exam
   where exam.id = target_exam_id and exam.mode = 'booklet' and exam.status = 'published'
     and private.student_can_access_exam(exam.id, (select auth.uid()))
     and (
       exam.start_window_ends_at is not null
       or (select private.current_exam_extension(exam.id, (select auth.uid()))).id is not null
     )
 )
 then raise exception 'Floating exam is not available' using errcode = '42501'; end if;
end;
$function$;

CREATE OR REPLACE FUNCTION private.attach_profile_phone_for_recovery(target_phone text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 local_phone text;
 matches uuid[];
 matched uuid;
begin
 -- Only the canonical GoTrue form produced by lib/phone-auth normalizeMobile.
 if target_phone is null or target_phone !~ '^989[0-9]{9}$' then return; end if;
 local_phone := '0' || pg_catalog.substr(target_phone, 3);

 -- Serialize concurrent calls for the same number.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('nova.forgot_phone_link:' || target_phone, 0));

 -- Number already belongs to an auth user (confirmed or not): keep GoTrue's behaviour.
 if exists(select 1 from auth.users u where u.phone = target_phone) then return; end if;

 -- registration_search_phone handles 09…, +989…, 989…, 00989…, spaces and Persian/Arabic digits.
 select pg_catalog.array_agg(m.id) into matches
 from (select p.id from public.profiles p
       where nullif(pg_catalog.btrim(p.phone), '') is not null
         and private.registration_search_phone(p.phone) = local_phone
       limit 2) m;
 if coalesce(pg_catalog.array_length(matches, 1), 0) <> 1 then return; end if;
 matched := matches[1];

 if exists(select 1 from private.student_account_blocks b where b.student_id = matched) then return; end if;
 -- Same condition private.guard_student_login_phone_change would raise on; also skip
 -- while a super-admin login operation for this number is running.
 if exists(select 1 from private.student_login_challenges c
           where (c.target_id = matched or c.phone = target_phone)
             and c.state in ('running', 'unknown') and c.expires_at > pg_catalog.now()) then return; end if;

 begin
  update auth.users u
     set phone = target_phone
   where u.id = matched
     and u.phone is null
     and u.phone_confirmed_at is null
     and coalesce(u.phone_change, '') = ''
     and u.email_confirmed_at is not null
     and u.deleted_at is null
     and u.is_sso_user = false
     and u.is_anonymous = false
     and (u.banned_until is null or u.banned_until <= pg_catalog.now())
     and u.aud = 'authenticated'
     and u.instance_id = '00000000-0000-0000-0000-000000000000'::uuid;
 exception when unique_violation then
  return; -- the number was taken concurrently (e.g. a phone signup); keep that account's behaviour
 end;
end;
$function$;

CREATE OR REPLACE FUNCTION private.biology_asset_unused(bucket text, path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select not exists(select 1 from private.biology_notes where (bucket='biology-notes-covers' and cover_path=path) or (bucket='biology-notes-pdf' and pdf_path=path));
$function$;

CREATE OR REPLACE FUNCTION private.biology_can_read_pdf(path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select private.current_user_role())='content_manager'::public.app_role or
 ((select private.biology_student_ok()) and exists(select 1 from private.biology_orders o join private.biology_notes n on n.id=o.note_id
  where o.student_id=(select auth.uid()) and o.status='approved' and n.pdf_path=path));
$function$;

CREATE OR REPLACE FUNCTION private.biology_desk_ok()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select private.current_user_role()) in ('content_manager'::public.app_role,'admin'::public.app_role);
$function$;

CREATE OR REPLACE FUNCTION private.biology_is_student(target text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.profiles p where p.id::text=target and p.role='student'::public.app_role);
$function$;

CREATE OR REPLACE FUNCTION private.biology_receipt_may_upload()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select private.biology_student_ok()) and exists(select 1 from private.biology_orders o where o.student_id=(select auth.uid()) and o.status='reserved' and o.expires_at>now());
$function$;

CREATE OR REPLACE FUNCTION private.biology_receipt_unused(path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select not exists(select 1 from private.biology_orders o where o.receipt_path=path);
$function$;

CREATE OR REPLACE FUNCTION private.biology_student_ok()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.profiles p join auth.users u on u.id=p.id where p.id=(select auth.uid()) and p.role='student'
  and (u.email_confirmed_at is not null or u.phone_confirmed_at is not null)
  and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id));
$function$;

CREATE OR REPLACE FUNCTION private.biology_super_admin_asset(bucket text, path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select private.current_user_role())='admin'::public.app_role and (select private.is_super_admin())
 and exists(select 1 from private.biology_notes n where
  (bucket='biology-notes-pdf' and n.pdf_path=path) or (bucket='biology-notes-covers' and n.cover_path=path));
$function$;

CREATE OR REPLACE FUNCTION private.box_exam_window(target_exam_id uuid, target_student_id uuid)
 RETURNS TABLE(starts_at timestamp with time zone, ends_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- A floating exam linked to a student's published planner box opens on that
  -- box's day, at the exam's own start and last-start times (Tehran clock).
  select ((box.day + (exam.starts_at at time zone 'Asia/Tehran')::time) at time zone 'Asia/Tehran'),
         ((box.day + (exam.start_window_ends_at at time zone 'Asia/Tehran')::time) at time zone 'Asia/Tehran')
  from public.exams exam
  cross join lateral (
    select min(plan.week_start + item.day_of_week) as day
    from public.weekly_plan_items item
    join public.weekly_plans plan on plan.id = item.plan_id
    where item.linked_exam_id = exam.id and plan.student_id = target_student_id
      and plan.status = 'published' and item.activity_type::text = 'exam'
  ) box
  where exam.id = target_exam_id and exam.start_window_ends_at is not null and box.day is not null;
$function$;

CREATE OR REPLACE FUNCTION private.check_routine_duration(target_plan_id uuid, target_day integer, target_slot integer, target_duration integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r jsonb; stored integer;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));
 select x.value into r from public.weekly_plans p cross join lateral jsonb_array_elements(p.routines) x(value)
 where p.id=target_plan_id and p.student_id=(select auth.uid()) and x.value->>'dayOfWeek'=target_day::text limit 1;
 stored := (r->>case when target_slot=1 then 'durationMinutes' else 'secondDurationMinutes' end)::integer;
 if stored is distinct from target_duration then raise exception 'Routine changed; reload' using errcode='40001'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION private.close_pending_renewal_on_service_event()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if new.event_type in ('resumed','course_resumed','course_activated','plan_review_continued') then
  update private.student_renewal_requests set status='reviewed', reviewed_at=new.occurred_at, reviewed_by=new.admin_id
  where student_id=new.student_id and status='pending' and created_at<=new.occurred_at;
 end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.counselor_can_review_exam(target_exam_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select private.current_user_role())='counselor' and exists(select 1 from public.exams e where e.id=target_exam_id and
 (e.counselor_id=(select auth.uid()) or (e.status='published' and exists(select 1 from public.counselor_students cs where cs.counselor_id=(select auth.uid()) and
 (exists(select 1 from public.exam_students es where es.exam_id=e.id and es.student_id=cs.student_id)
 or exists(select 1 from public.exam_attempts a where a.exam_id=e.id and a.student_id=cs.student_id))))));
$function$;

CREATE OR REPLACE FUNCTION private.counselor_currently_assigned(target_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select (select private.current_user_role())='counselor'::public.app_role and private.student_services_active(target_student_id) and exists(select 1 from public.counselor_students cs where cs.student_id=target_student_id and cs.counselor_id=(select auth.uid())); $function$;

CREATE OR REPLACE FUNCTION private.current_exam_extension(target_exam_id uuid, target_student_id uuid)
 RETURNS exam_extensions
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select extension.*
  from public.exam_extensions extension
  where extension.exam_id = target_exam_id
    and extension.student_id = target_student_id;
$function$;

CREATE OR REPLACE FUNCTION private.current_user_role()
 RETURNS app_role
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select role from public.profiles where id = (select auth.uid());
$function$;

CREATE OR REPLACE FUNCTION private.editorial_payload(kind text, payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare fields text[]; result jsonb;
begin
 if coalesce(kind,'') not in ('resources','news','podcasts') or jsonb_typeof(payload)<>'object' then raise exception 'Invalid content'; end if;
 fields:=array['title','summary','body'];
 if kind in ('resources','podcasts') then fields:=fields||array['resource_type','grade','subject']; end if;
 if kind='news' then fields:=fields||array['source_name','source_url','source_published_at']; end if;
 if kind='podcasts' then fields:=fields||array['audio_url','audio_seconds']; end if;
 select coalesce(jsonb_object_agg(key,value),'{}'::jsonb) into result from jsonb_each(payload) where key=any(fields);
 if coalesce(char_length(result->>'title'),0) not between 3 and 160 or coalesce(char_length(result->>'summary'),0)>400 or coalesce(char_length(result->>'body'),0) not between 20 and 500000 then raise exception 'Invalid content length'; end if;
 if (result->>'body')::jsonb->>'type' is distinct from 'doc' then raise exception 'Invalid document'; end if;
 if kind in ('resources','podcasts') and (coalesce(result->>'resource_type','') not in ('konkur','final_exam') or (result->>'grade' is not null and (result->>'grade')::integer not in (10,11,12))) then raise exception 'Invalid classification'; end if;
 if kind='news' and (coalesce(char_length(result->>'source_name'),0) not between 2 and 120 or coalesce(result->>'source_url','') !~ '^https?://[^[:space:]]+$' or (result->>'source_published_at') is null or (result->>'source_published_at')::date>current_date) then raise exception 'Invalid news source'; end if;
 if kind='podcasts' and result->>'audio_url' is not null and (result->>'audio_url') !~ '^https://[^[:space:]]+$' then raise exception 'Invalid audio'; end if;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION private.exam_extension_is_missed(target_exam_id uuid, target_student_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare exam public.exams; box_end timestamptz;
begin
  select * into exam from public.exams where id = target_exam_id;
  if exam.id is null or exists (
    select 1 from public.exam_attempts attempt
    where attempt.exam_id = target_exam_id
      and attempt.student_id = target_student_id
      and attempt.submitted_at is not null
  ) then
    return false;
  end if;
  if exists (
    select 1 from public.exam_sessions session
    where session.exam_id = target_exam_id
      and session.student_id = target_student_id
      and session.expires_at > now()
  ) then
    return false;
  end if;
  if exam.start_window_ends_at is null then
    return now() >= exam.starts_at + exam.duration_minutes * interval '1 minute';
  end if;
  select box.ends_at into box_end from private.box_exam_window(target_exam_id, target_student_id) box;
  return now() >= coalesce(box_end, exam.start_window_ends_at);
end;
$function$;

CREATE OR REPLACE FUNCTION private.grade_booklet_exam(target_exam_id uuid, target_answers jsonb)
 RETURNS TABLE(score numeric, correct_answers smallint, incorrect_answers smallint, unanswered_count smallint, total_questions smallint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  exam_record record;
  booklet_record record;
  total_q integer := 0;
  correct_count integer := 0;
  incorrect_count integer := 0;
  unanswered integer := 0;
  calculated_score numeric := 0;
  q_idx integer;
  student_choice integer;
  correct_choice integer;
begin
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can submit exams';
  end if;

  select * into exam_record
  from public.exams exam
  where exam.id = target_exam_id
    and exam.status = 'published'
    and private.student_can_access_exam(exam.id,(select auth.uid()));

  if exam_record.id is null then
    raise exception 'Exam is not available';
  end if;

  if exam_record.start_window_ends_at is null and
    (clock_timestamp()<exam_record.starts_at or clock_timestamp()>exam_record.starts_at+exam_record.duration_minutes*interval '1 minute'+interval '30 seconds')
  then raise exception 'Exam submission window is closed' using errcode='42501';end if;

  if exists (
    select 1 from public.exam_attempts
    where exam_id = target_exam_id and student_id = (select auth.uid())
  ) then
    raise exception 'You have already submitted this exam';
  end if;

  if jsonb_typeof(target_answers) <> 'object' then
    raise exception 'Invalid answers format';
  end if;

  for booklet_record in
    select * from public.exam_booklets
    where exam_id = target_exam_id
    order by sort_order asc
  loop
    for q_idx in booklet_record.start_question_number .. booklet_record.end_question_number
    loop
      total_q := total_q + 1;
      
      if (target_answers ? q_idx::text) and (target_answers->>q_idx::text) ~ '^[1-4]$' then
        student_choice := (target_answers->>q_idx::text)::integer;
      else
        student_choice := null;
      end if;

      if (booklet_record.key_answers ? q_idx::text) and (booklet_record.key_answers->>q_idx::text) ~ '^[1-4]$' then
        correct_choice := (booklet_record.key_answers->>q_idx::text)::integer;
      else
        correct_choice := null;
      end if;

      if student_choice is null then
        unanswered := unanswered + 1;
      elsif correct_choice is not null and student_choice = correct_choice then
        correct_count := correct_count + 1;
      elsif correct_choice is not null and student_choice <> correct_choice then
        incorrect_count := incorrect_count + 1;
      else
        unanswered := unanswered + 1;
      end if;
    end loop;
  end loop;

  if total_q = 0 then
    raise exception 'Exam has no questions';
  end if;

  calculated_score := round((correct_count * 3 - incorrect_count) * 100.0 / (total_q * 3),2);

  insert into public.exam_attempts (
    exam_id,
    student_id,
    answers,
    score,
    correct_answers,
    incorrect_answers,
    unanswered_count,
    total_questions,
    submitted_at
  ) values (
    target_exam_id,
    (select auth.uid()),
    target_answers,
    calculated_score,
    correct_count::smallint,
    incorrect_count::smallint,
    unanswered::smallint,
    total_q::smallint,
    now()
  );

  return query select
    calculated_score,
    correct_count::smallint,
    incorrect_count::smallint,
    unanswered::smallint,
    total_q::smallint;
end;
$function$;

CREATE OR REPLACE FUNCTION private.guard_blocked_student_role_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if new.role is distinct from old.role and exists(select 1 from private.student_account_blocks where student_id=old.id) then raise exception 'Unblock this student before changing their role' using errcode='23514'; end if;return new;end;$function$;

CREATE OR REPLACE FUNCTION private.guard_editorial_live()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 if current_user in ('anon','authenticated') or (auth.uid() is not null and (select private.current_user_role()) is distinct from 'content_manager'::public.app_role) then
   raise exception 'Use the editorial submission workflow' using errcode='42501';
 end if;
 if tg_op='DELETE' then return old; end if;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.guard_student_account_block_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare target_role public.app_role;
begin select role into target_role from public.profiles where id=new.student_id for update; if not found or target_role is distinct from 'student'::public.app_role then raise exception 'Only student accounts may be blocked' using errcode='23514'; end if;return new;end;$function$;

CREATE OR REPLACE FUNCTION private.guard_student_login_phone_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if new.phone is distinct from old.phone and exists (
   select 1 from private.student_login_challenges c
   where c.target_id=old.id and c.state in ('running','unknown') and c.expires_at > now()
 ) then raise exception 'Student login operation in progress'; end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.guard_student_login_role_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if new.role is distinct from old.role and exists (
   select 1 from private.student_login_challenges c
   where c.target_id=old.id and c.state in ('running','unknown') and c.expires_at > now()
 ) then raise exception 'Student login operation in progress'; end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.guard_student_service_resume()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if old.registration_status='disabled' and new.registration_status is distinct from 'disabled' and not (new.registration_status='active' and (select private.current_user_role())='admin'::public.app_role and coalesce(current_setting('nova.resuming_student',true),'')=old.id::text) then raise exception 'Disabled student requires an audited admin resume'; end if; return new; end;$function$;

CREATE OR REPLACE FUNCTION private.is_approved_counselor()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(select 1 from public.counselor_profiles where user_id = (select auth.uid()) and approval_status = 'approved');
$function$;

CREATE OR REPLACE FUNCTION private.is_own_student_account_blocked()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$select exists(select 1 from private.student_account_blocks where student_id=(select auth.uid()));$function$;

CREATE OR REPLACE FUNCTION private.is_super_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from private.super_admins s join public.profiles p on p.id=s.user_id where s.user_id=(select auth.uid()) and p.role='admin'); $function$;

CREATE OR REPLACE FUNCTION private.konkur_template(field text)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
 select ($templates${"mathematics": [{"title": "ریاضی", "questionCount": 40, "durationMinutes": 70, "subjects": [{"id": "math", "title": "ریاضی", "start": 1, "end": 40}]}, {"title": "فیزیک و شیمی", "questionCount": 65, "durationMinutes": 75, "subjects": [{"id": "physics", "title": "فیزیک", "start": 41, "end": 75}, {"id": "chemistry", "title": "شیمی", "start": 76, "end": 105}]}], "experimental_sciences": [{"title": "زیست‌شناسی", "questionCount": 45, "durationMinutes": 45, "subjects": [{"id": "biology", "title": "زیست‌شناسی", "start": 1, "end": 45}]}, {"title": "فیزیک و شیمی", "questionCount": 65, "durationMinutes": 75, "subjects": [{"id": "physics", "title": "فیزیک", "start": 46, "end": 75}, {"id": "chemistry", "title": "شیمی", "start": 76, "end": 110}]}, {"title": "ریاضی و زمین‌شناسی", "questionCount": 45, "durationMinutes": 60, "subjects": [{"id": "math", "title": "ریاضی", "start": 111, "end": 140}, {"id": "geology", "title": "زمین‌شناسی", "start": 141, "end": 155}]}], "humanities": [{"title": "ریاضی، ادبیات، علوم اجتماعی و روان‌شناسی", "questionCount": 80, "durationMinutes": 85, "subjects": [{"id": "math", "title": "ریاضی", "start": 1, "end": 20}, {"id": "literature", "title": "زبان و ادبیات فارسی", "start": 21, "end": 50}, {"id": "social", "title": "علوم اجتماعی", "start": 51, "end": 65}, {"id": "psychology", "title": "روان‌شناسی", "start": 66, "end": 80}]}, {"title": "عربی، تاریخ، جغرافیا، فلسفه و منطق و اقتصاد", "questionCount": 80, "durationMinutes": 75, "subjects": [{"id": "arabic", "title": "زبان عربی", "start": 81, "end": 100}, {"id": "history", "title": "تاریخ", "start": 101, "end": 113}, {"id": "geography", "title": "جغرافیا", "start": 114, "end": 125}, {"id": "philosophy", "title": "فلسفه و منطق", "start": 126, "end": 145}, {"id": "economics", "title": "اقتصاد", "start": 146, "end": 160}]}], "arts": [{"title": "دروس تخصصی هنر", "questionCount": 100, "durationMinutes": 115, "subjects": [{"id": "art", "title": "درک عمومی هنر", "start": 1, "end": 50}, {"id": "art-math", "title": "درک عمومی ریاضی و فیزیک", "start": 51, "end": 80}, {"id": "visual", "title": "خلاقیت تصویری و تجسمی", "start": 81, "end": 100}]}], "foreign_languages": [{"title": "زبان تخصصی", "questionCount": 70, "durationMinutes": 105, "subjects": [{"id": "language", "title": "زبان تخصصی", "start": 1, "end": 70}]}]}$templates$::jsonb)->field;
$function$;

CREATE OR REPLACE FUNCTION private.lock_started_floating_exam()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if exists(select 1 from public.exam_sessions where exam_id=old.id) then
 raise exception 'An exam with started sessions cannot be edited'; end if;
 return new;
end $function$;

CREATE OR REPLACE FUNCTION private.normalize_student_name(value text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
 select regexp_replace(translate(lower(coalesce(value,'')),'يىك‌','ییک '),'[[:space:]]+',' ','g');
$function$;

CREATE OR REPLACE FUNCTION private.planner_archive_changed_item_reviews()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if tg_op='DELETE' then
  perform private.planner_archive_item_reviews(old.id); return old;
 end if;
 if (new.day_of_week,new.subject,new.chapter,new.activity_type)
   is distinct from (old.day_of_week,old.subject,old.chapter,old.activity_type) then
  perform private.planner_archive_item_reviews(old.id);
 end if;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_archive_changed_topic_reviews()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare previous_topics jsonb; next_topics jsonb; target uuid;
begin
 target:=case when tg_op='DELETE' then old.item_id else new.item_id end;
 previous_topics:=case when tg_op='INSERT' then '[]'::jsonb else coalesce(old.data->'topics','[]'::jsonb) end;
 next_topics:=case when tg_op='DELETE' then '[]'::jsonb else coalesce(new.data->'topics','[]'::jsonb) end;
 if previous_topics is distinct from next_topics then perform private.planner_archive_item_reviews(target); end if;
 if tg_op='DELETE' then return old; end if; return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_archive_item_reviews(target_item_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then return; end if;
 insert into private.planner_review_history(student_id,source_item_id,review_offset,due_date,subject,chapter,topics,completed_at)
 select p.student_id,i.id,c.review_offset,p.week_start+i.day_of_week+c.review_offset,i.subject,i.chapter,
   coalesce(e.data->'topics','[]'::jsonb),c.completed_at
 from public.weekly_plan_items i join public.weekly_plans p on p.id=i.plan_id
 join private.planner_review_completions c on c.item_id=i.id
 left join private.planner_item_extras e on e.item_id=i.id
 where i.id=target_item_id and p.status='published'::public.content_status;
 delete from private.planner_review_completions c where c.item_id=target_item_id;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_cancel_removed_source_reviews()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if tg_op='DELETE' or (new.day_of_week,new.subject,new.chapter,new.activity_type) is distinct from (old.day_of_week,old.subject,old.chapter,old.activity_type) then
  update private.planner_spaced_reviews set cancelled_at=now()
  where source_item_id=old.id and completed_at is null and cancelled_at is null
    and due_date>=timezone('Asia/Tehran',now())::date;
 end if;
 if tg_op='DELETE' then return old;end if;return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.planner_capture_first_item_tick()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 insert into private.planner_first_item_ticks(item_id,student_id,first_checked_at)
 values(new.item_id,new.student_id,coalesce(new.checked_at,new.completed_at,now()))
 on conflict(item_id) do nothing;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_edit_floor()
 RETURNS date
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 -- Counselors may plan/edit up to 28 days back (Tehran). Keep in sync with lib/planner-edit-window.ts.
 select timezone('Asia/Tehran',now())::date - 28;
$function$;

CREATE OR REPLACE FUNCTION private.planner_forget_changed_item_extras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (new.subject,new.chapter,new.day_of_week,new.activity_type)
    is distinct from (old.subject,old.chapter,old.day_of_week,old.activity_type) then
  delete from private.planner_item_extras where item_id=old.id;
 end if;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_generate_spaced_after_extras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin perform private.planner_generate_spaced_reviews(new.item_id);return new;end;$function$;

CREATE OR REPLACE FUNCTION private.planner_generate_spaced_after_tick()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin perform private.planner_generate_spaced_reviews(new.item_id);return new;end;$function$;

CREATE OR REPLACE FUNCTION private.planner_generate_spaced_reviews(target_item_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 insert into private.planner_spaced_reviews(student_id,source_item_id,review_offset,due_date,subject,chapter,topics,review)
 select p.student_id,i.id,o.days,(timezone('Asia/Tehran',f.first_checked_at)::date + o.days),i.subject,i.chapter,
   coalesce(e.data->'topics','[]'::jsonb),e.data->'review'
 from public.weekly_plan_items i join public.weekly_plans p on p.id=i.plan_id
 join private.planner_item_extras e on e.item_id=i.id
 join private.planner_first_item_ticks f on f.item_id=i.id and f.student_id=p.student_id
 cross join (values (3::smallint),(7::smallint),(30::smallint),(90::smallint)) o(days)
 where i.id=target_item_id and p.status='published'::public.content_status
   and i.activity_type::text not in ('external_simulation_exam','makeup')
   and e.data->'review'->>'schedule'='spaced4'
 on conflict(source_item_id,review_offset) do nothing;
end;$function$;

CREATE OR REPLACE FUNCTION private.planner_persist_published_extras(target_plan_id uuid, target_items jsonb, target_extras jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare idx bigint; item jsonb; extra jsonb; matched uuid; match_count integer;
begin
 if target_plan_id is null or jsonb_typeof(target_items) is distinct from 'array'
  or jsonb_typeof(target_extras) is distinct from 'object'
  or jsonb_typeof(target_extras->'week') is distinct from 'object'
  or jsonb_typeof(target_extras->'items') is distinct from 'array'
  or jsonb_array_length(target_items) <> jsonb_array_length(target_extras->'items')
  or octet_length(target_extras::text)>200000
 then raise exception 'Invalid plan extras' using errcode='22023'; end if;
 if not exists(select 1 from public.weekly_plans p where p.id=target_plan_id and p.counselor_id=(select auth.uid()) and p.status='published'::public.content_status) then
  raise exception 'Plan not available' using errcode='42501';
 end if;
 if exists(select 1 from jsonb_array_elements(target_extras->'items') x(value)
  where jsonb_typeof(x.value) not in ('object','null')) then
  raise exception 'Invalid item extras' using errcode='22023';
 end if;
 insert into private.planner_week_extras(plan_id,data) values(target_plan_id,target_extras->'week')
 on conflict(plan_id) do update set data=excluded.data;
 for idx,item in select ordinality-1,value from jsonb_array_elements(target_items) with ordinality as x(value,ordinality) loop
  extra := target_extras->'items'->idx::integer;
  select count(*)::integer,(array_agg(i.id))[1] into match_count,matched from public.weekly_plan_items i
  where i.plan_id=target_plan_id and i.sort_order=idx and i.day_of_week=(item->>'dayOfWeek')::smallint;
  if match_count<>1 then raise exception 'Cannot match published activity extras' using errcode='40001'; end if;
  -- A ticked activity is immutable in the legacy editor; extending its visible
  -- topic/action metadata must not allow that protection to be bypassed.
  if exists(select 1 from public.weekly_plan_item_completions c where c.item_id=matched)
    and extra is distinct from coalesce((select e.data from private.planner_item_extras e where e.item_id=matched),'null'::jsonb) then
    raise exception 'Completed plan activity cannot be changed' using errcode='PZ001';
  end if;
  if jsonb_typeof(extra)='null' then
    delete from private.planner_item_extras where item_id=matched;
  else
    insert into private.planner_item_extras(item_id,data) values(matched,extra)
    on conflict(item_id) do update set data=excluded.data;
  end if;
 end loop;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_protect_spaced_review_setting()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if old.data->'review'->>'schedule'='spaced4'
    and (tg_op='DELETE' or (old.data->'review') is distinct from (new.data->'review'))
    and exists(select 1 from private.planner_first_item_ticks f where f.item_id=old.item_id)
    and (tg_op<>'DELETE' or (exists(select 1 from public.weekly_plan_items i where i.id=old.item_id)
      and exists(select 1 from private.planner_spaced_reviews r where r.source_item_id=old.item_id
        and r.cancelled_at is null and r.completed_at is null and r.due_date>=timezone('Asia/Tehran',now())::date))) then
   raise exception 'Review settings are protected after first tick' using errcode='PZ001';
 end if;
 if tg_op='DELETE' then return old;end if;return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.planner_publish_working_draft_unvalidated(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := (select auth.uid());
  draft private.planner_working_drafts%rowtype;
  current_updated_at timestamptz;
  saved_id uuid;
  review_transfer jsonb;
begin
  perform private.require_planner_draft_access(target_student_id);
  if target_week_start is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then
    raise exception 'Invalid draft' using errcode='22023';
  end if;
  -- The legacy v8/v9 path locks an existing plan row before the student lock.
  -- Keep that order, and acquire the assignment row after the student lock as
  -- the study-update path does, to avoid a lock-order cycle.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text || ':' || target_student_id::text || ':' || target_week_start::text, 73418));
  select * into draft from private.planner_working_drafts d
  where d.counselor_id=me and d.student_id=target_student_id and d.week_start=target_week_start for update;
  if not found or draft.revision::text <> expected_revision then
    raise exception 'Draft has changed' using errcode='40001';
  end if;
  if draft.plan_id is not null then
    select p.updated_at into current_updated_at from public.weekly_plans p
    where p.id=draft.plan_id and p.counselor_id=me and p.student_id=target_student_id and p.week_start=target_week_start for update;
    if not found or current_updated_at is distinct from draft.base_plan_updated_at then
      raise exception 'Published plan has changed' using errcode='40001';
    end if;
  end if;
  -- Older save endpoints take the student lock before the plan row, whereas
  -- v8/v9 take the plan row first. Never wait while holding a plan row: if an
  -- older writer holds this lock, abort safely instead of forming a deadlock.
  if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text, 73033)) then
    raise exception 'Student plan is busy; retry publication' using errcode='40001';
  end if;
  perform 1 from public.counselor_students where counselor_id=me and student_id=target_student_id for update;
  if not found then raise exception 'Student not available' using errcode='42501'; end if;
  perform private.require_planner_draft_access(target_student_id);
  if draft.plan_id is null and exists (select 1 from public.weekly_plans p where p.counselor_id=me and p.student_id=target_student_id and p.week_start=target_week_start) then
    raise exception 'Plan has changed' using errcode='40001';
  end if;

  -- Drafts may be incomplete while editing. Reject malformed snapshots instead
  -- of silently dropping any data, and let v9 validate the complete plan.
  if jsonb_typeof(draft.snapshot->'title') is distinct from 'string'
     or jsonb_typeof(draft.snapshot->'notes') is distinct from 'string'
     or jsonb_typeof(draft.snapshot->'items') is distinct from 'array'
     or jsonb_typeof(draft.snapshot->'routines') is distinct from 'array' then
    raise exception 'Draft is incomplete' using errcode='22023';
  end if;
  review_transfer := private.planner_stage_review_transfer(draft.plan_id,draft.snapshot->'items',draft.snapshot->'extras');
  saved_id := public.save_weekly_plan_v9(
    draft.plan_id, target_student_id, target_week_start,
    draft.snapshot->>'title', draft.snapshot->>'notes', 'published'::public.content_status,
    draft.snapshot->'items', draft.snapshot->'routines'
  );
  -- Optional rich metadata is installed in migration 122. Store it in the same
  -- transaction as the legacy plan; any mapping/validation failure rolls both back.
  if draft.snapshot ? 'extras' then
    perform private.planner_persist_published_extras(saved_id,draft.snapshot->'items',draft.snapshot->'extras');
  end if;
  perform private.planner_restore_review_transfer(saved_id,review_transfer);
  delete from private.planner_working_drafts d where d.counselor_id=me and d.student_id=target_student_id
    and d.week_start=target_week_start and d.revision::text=expected_revision;
  if not found then raise exception 'Draft has changed' using errcode='40001'; end if;
  return saved_id;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_restore_review_transfer(target_plan uuid, stage jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare entry jsonb; mark jsonb; item uuid; count_items integer;
begin
 for entry in select value from jsonb_array_elements(stage) loop
  select count(*)::integer,(array_agg(i.id))[1] into count_items,item from public.weekly_plan_items i
   where i.plan_id=target_plan and i.sort_order=(entry->>'index')::integer and i.day_of_week=(entry->>'day')::smallint;
  if count_items<>1 then raise exception 'Cannot match review source' using errcode='40001'; end if;
  for mark in select value from jsonb_array_elements(entry->'marks') loop
   insert into private.planner_review_completions(item_id,review_offset,completed_at)
   values(item,(mark->>'offset')::smallint,(mark->>'completed_at')::timestamptz);
  end loop;
 end loop;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_stage_review_transfer(target_plan uuid, target_items jsonb, target_extras jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare idx bigint; item jsonb; source_text text; source_id uuid; source public.weekly_plan_items%rowtype;
 new_topics jsonb; old_topics jsonb; stage jsonb:='[]'::jsonb; marks jsonb; seen uuid[]:=array[]::uuid[];
begin
 if target_plan is null then return stage; end if;
 for idx,item in select ordinality-1,value from jsonb_array_elements(target_items) with ordinality as x(value,ordinality) loop
  source_text:=coalesce(nullif(item->>'sourceItemId',''),nullif(item->>'id',''));
  if source_text is null then continue; end if;
  if source_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception 'Invalid source item' using errcode='22023'; end if;
  source_id:=source_text::uuid;
  if source_id=any(seen) then raise exception 'Duplicate source item' using errcode='22023'; end if;
  seen:=array_append(seen,source_id);
  select * into source from public.weekly_plan_items where id=source_id and plan_id=target_plan;
  if not found then raise exception 'Source item not available' using errcode='40001'; end if;
  if not exists(select 1 from private.planner_review_completions where item_id=source_id) then continue; end if;
  if (source.day_of_week,source.subject,coalesce(source.chapter,''),source.activity_type::text)
    is distinct from ((item->>'dayOfWeek')::smallint,btrim(item->>'subject'),btrim(coalesce(item->>'chapter','')),item->>'activityType') then continue; end if;
  select coalesce(e.data->'topics','[]'::jsonb) into old_topics from private.planner_item_extras e where e.item_id=source_id;
  old_topics:=coalesce(old_topics,'[]'::jsonb);
  new_topics:=case when jsonb_typeof(target_extras->'items')='array'
    then coalesce(target_extras->'items'->idx::integer->'topics','[]'::jsonb) else '[]'::jsonb end;
  if old_topics is distinct from new_topics then continue; end if;
  select jsonb_agg(jsonb_build_object('offset',review_offset,'completed_at',completed_at) order by review_offset)
   into marks from private.planner_review_completions where item_id=source_id;
  stage:=stage||jsonb_build_array(jsonb_build_object('index',idx,'day',source.day_of_week,'marks',marks));
  delete from private.planner_review_completions where item_id=source_id;
 end loop;
 return stage;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_validate_publication(target_student_id uuid, target_plan_id uuid, target_week_start date, snapshot jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 catalog constant jsonb := $catalog${"finals":{"null":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":[],"11":[],"12":[]},"mathematics":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱"],"11":["حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲"],"12":["حسابان ۲","هندسه ۳","ریاضیات گسسته","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"]},"experimental_sciences":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["زیست‌شناسی ۱","ریاضی ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱"],"11":["زیست‌شناسی ۲","ریاضی ۲","فیزیک ۲","شیمی ۲","زمین‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","آزمایشگاه علوم تجربی ۲"],"12":["زیست‌شناسی ۳","ریاضی ۳","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"]},"humanities":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جغرافیای ایران","جامعه‌شناسی ۱","منطق","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱"],"11":["ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","انسان و محیط زیست","تربیت بدنی ۲"],"12":["ریاضی و آمار ۳","علوم و فنون ادبی ۳","عربی ۳ تخصصی","تاریخ ۳","جغرافیا ۳","جامعه‌شناسی ۳","فلسفه ۲","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳"]},"arts":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":[],"11":[],"12":[]},"foreign_languages":{"9":["ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":[],"11":[],"12":[]}},"routines":{"null":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","زیست‌شناسی ۱","ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جامعه‌شناسی ۱","منطق","درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی","زبان تخصصی"],"11":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲","زیست‌شناسی ۱","زیست‌شناسی ۲","ریاضی ۲","ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جامعه‌شناسی ۱","منطق","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی","زبان تخصصی"],"12":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲","حسابان ۲","هندسه ۳","ریاضیات گسسته","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی","زیست‌شناسی ۱","زیست‌شناسی ۲","ریاضی ۲","زیست‌شناسی ۳","ریاضی ۳","ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جامعه‌شناسی ۱","منطق","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","ریاضی و آمار ۳","علوم و فنون ادبی ۳","عربی ۳ تخصصی","تاریخ ۳","جغرافیا ۳","جامعه‌شناسی ۳","فلسفه ۲","درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی","زبان تخصصی"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲","حسابان ۲","هندسه ۳","ریاضیات گسسته","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی","زیست‌شناسی ۱","زیست‌شناسی ۲","ریاضی ۲","زیست‌شناسی ۳","ریاضی ۳","ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جامعه‌شناسی ۱","منطق","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","ریاضی و آمار ۳","علوم و فنون ادبی ۳","عربی ۳ تخصصی","تاریخ ۳","جغرافیا ۳","جامعه‌شناسی ۳","فلسفه ۲","درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی","زبان تخصصی"]},"mathematics":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱"],"11":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲"],"12":["ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲","حسابان ۲","هندسه ۳","ریاضیات گسسته","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","ریاضی ۱","هندسه ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","حسابان ۱","هندسه ۲","آمار و احتمال","فیزیک ۲","شیمی ۲","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","زمین‌شناسی","آزمایشگاه علوم تجربی ۲","حسابان ۲","هندسه ۳","ریاضیات گسسته","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"]},"experimental_sciences":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["زیست‌شناسی ۱","ریاضی ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱"],"11":["زیست‌شناسی ۱","ریاضی ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","زیست‌شناسی ۲","ریاضی ۲","فیزیک ۲","شیمی ۲","زمین‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","آزمایشگاه علوم تجربی ۲"],"12":["زیست‌شناسی ۱","ریاضی ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","زیست‌شناسی ۲","ریاضی ۲","فیزیک ۲","شیمی ۲","زمین‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","آزمایشگاه علوم تجربی ۲","زیست‌شناسی ۳","ریاضی ۳","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","زیست‌شناسی ۱","ریاضی ۱","فیزیک ۱","شیمی ۱","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","عربی زبان قرآن ۱","جغرافیای ایران","تفکر و سواد رسانه‌ای","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","آزمایشگاه علوم تجربی ۱","زیست‌شناسی ۲","ریاضی ۲","فیزیک ۲","شیمی ۲","زمین‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","عربی زبان قرآن ۲","انسان و محیط زیست","تربیت بدنی ۲","تاریخ معاصر ایران","آزمایشگاه علوم تجربی ۲","زیست‌شناسی ۳","ریاضی ۳","فیزیک ۳","شیمی ۳","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","عربی زبان قرآن ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳","علوم اجتماعی"]},"humanities":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جغرافیای ایران","جامعه‌شناسی ۱","منطق","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱"],"11":["ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جغرافیای ایران","جامعه‌شناسی ۱","منطق","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","انسان و محیط زیست","تربیت بدنی ۲"],"12":["ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جغرافیای ایران","جامعه‌شناسی ۱","منطق","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","تفکر و سواد رسانه‌ای","آمادگی دفاعی","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","انسان و محیط زیست","تربیت بدنی ۲","ریاضی و آمار ۳","علوم و فنون ادبی ۳","عربی ۳ تخصصی","تاریخ ۳","جغرافیا ۳","جامعه‌شناسی ۳","فلسفه ۲","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","ریاضی و آمار ۱","علوم و فنون ادبی ۱","عربی ۱ تخصصی","اقتصاد","تاریخ ۱","جغرافیای ایران","جامعه‌شناسی ۱","منطق","فارسی ۱","نگارش ۱","تعلیمات دینی ۱","زبان خارجی ۱","تفکر و سواد رسانه‌ای","کارگاه کارآفرینی و تولید","تربیت بدنی ۱","ریاضی و آمار ۲","علوم و فنون ادبی ۲","عربی ۲ تخصصی","تاریخ ۲","جغرافیا ۲","جامعه‌شناسی ۲","فلسفه ۱","روان‌شناسی","فارسی ۲","نگارش ۲","تعلیمات دینی ۲","زبان خارجی ۲","انسان و محیط زیست","تربیت بدنی ۲","ریاضی و آمار ۳","علوم و فنون ادبی ۳","عربی ۳ تخصصی","تاریخ ۳","جغرافیا ۳","جامعه‌شناسی ۳","فلسفه ۲","فارسی ۳","نگارش ۳","تعلیمات دینی ۳","زبان خارجی ۳","سلامت و بهداشت","مدیریت خانواده و سبک زندگی","تربیت بدنی ۳"]},"arts":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی"],"11":["درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی"],"12":["درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","درک عمومی هنر","درک عمومی ریاضی و فیزیک","خلاقیت تصویری و تجسمی"]},"foreign_languages":{"9":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی"],"10":["زبان تخصصی"],"11":["زبان تخصصی"],"12":["زبان تخصصی"],"null":["هوش و استعداد تحلیلی","ریاضی","علوم تجربی","فارسی","نگارش","مطالعات اجتماعی","عربی","زبان انگلیسی","کتاب کار زبان انگلیسی","آموزش قرآن","پیام‌های آسمان","کار و فناوری","فرهنگ و هنر","آمادگی دفاعی","زبان تخصصی"]}}}$catalog$::jsonb;
 field text; grade integer; field_key text; grade_key text; previous_routines jsonb;
 entries jsonb; entry jsonb; routine jsonb; extra jsonb; topic jsonb; subject text; track text; activity text; publisher text;
 item_grade integer; i integer; seen integer[] := array[]::integer[]; allowed jsonb;
 today date := private.planner_edit_floor(); -- first editable day (counselor past-edit window)
begin
 if jsonb_typeof(snapshot) is distinct from 'object' or jsonb_typeof(snapshot->'title') is distinct from 'string'
  or jsonb_typeof(snapshot->'notes') is distinct from 'string'
  or length(snapshot->>'title')>120 or length(snapshot->>'notes')>2000
  or jsonb_typeof(snapshot->'items') is distinct from 'array' or jsonb_array_length(snapshot->'items')>100
  or jsonb_typeof(snapshot->'routines') is distinct from 'array' or jsonb_array_length(snapshot->'routines')<>7
  or target_week_start is null or target_week_start+6<today or (target_plan_id is null and target_week_start<today)
 then raise exception 'Invalid planner publication' using errcode='22023'; end if;
 if jsonb_array_length(snapshot->'items')=0 and not exists(select 1 from public.weekly_plans p where p.id=target_plan_id and p.status='published'::public.content_status) then
  raise exception 'Missing plan activities' using errcode='22023'; end if;
 select p.study_field::text,p.grade into field,grade from public.profiles p where p.id=target_student_id for share;
 if not found then raise exception 'Student not available' using errcode='42501'; end if;
 field_key:=case when catalog->'routines' ? coalesce(field,'null') then coalesce(field,'null') else 'null' end;
 grade_key:=case when grade in (9,10,11,12) then grade::text else 'null' end;
 allowed:=catalog->'routines'->field_key->grade_key;
 select p.routines into previous_routines from public.weekly_plans p where p.id=target_plan_id and p.counselor_id=(select auth.uid());
 for routine in select value from jsonb_array_elements(snapshot->'routines') loop
  if jsonb_typeof(routine) is distinct from 'object' or jsonb_typeof(routine->'dayOfWeek') is distinct from 'number'
   or (routine->>'dayOfWeek') !~ '^[0-6]$' then raise exception 'Invalid routine' using errcode='22023'; end if;
  i:=(routine->>'dayOfWeek')::integer;
  if i=any(seen) then raise exception 'Duplicate routine day' using errcode='22023'; end if;
  seen:=array_append(seen,i);
  foreach subject in array array[coalesce(routine->>'subject',''),coalesce(routine->>'secondSubject','')] loop
   subject:=btrim(subject);
   if length(subject)>100 or (subject<>'' and not (allowed ? subject) and not exists(
    select 1 from jsonb_array_elements(coalesce(previous_routines,'[]'::jsonb)) r
    where subject in (btrim(coalesce(r->>'subject','')),btrim(coalesce(r->>'secondSubject','')))
   )) then raise exception 'Invalid routine subject' using errcode='22023'; end if;
  end loop;
  if length(coalesce(routine->>'details',''))>500 or length(coalesce(routine->>'secondDetails',''))>500 then raise exception 'Invalid routine details' using errcode='22023'; end if;
 end loop;
 if jsonb_typeof(snapshot->'extras') is distinct from 'object'
  or jsonb_typeof(snapshot->'extras'->'week') is distinct from 'object'
  or jsonb_typeof(snapshot->'extras'->'items') is distinct from 'array'
  or jsonb_array_length(snapshot->'extras'->'items')<>jsonb_array_length(snapshot->'items') then
  raise exception 'Invalid plan metadata' using errcode='22023'; end if;
 foreach subject in array array['goal','wakeTime','sleepTime','mobileLimit'] loop
  if snapshot->'extras'->'week' ? subject and jsonb_typeof(snapshot->'extras'->'week'->subject) not in ('string','null') then raise exception 'Invalid week metadata' using errcode='22023'; end if;
 end loop;
 if length(coalesce(snapshot->'extras'->'week'->>'goal',''))>300 or length(coalesce(snapshot->'extras'->'week'->>'mobileLimit',''))>100
  or coalesce(snapshot->'extras'->'week'->>'wakeTime','') !~ '^([0-1][0-9]|2[0-3]):[0-5][0-9]$|^$'
  or coalesce(snapshot->'extras'->'week'->>'sleepTime','') !~ '^([0-1][0-9]|2[0-3]):[0-5][0-9]$|^$'
 then raise exception 'Invalid week metadata' using errcode='22023'; end if;
 for extra in select value from jsonb_array_elements(snapshot->'extras'->'items') loop
  if jsonb_typeof(extra) not in ('object','null') then raise exception 'Invalid item metadata' using errcode='22023'; end if;
  if jsonb_typeof(extra)='object' and extra ? 'topics' then
   if jsonb_typeof(extra->'topics') is distinct from 'array' or jsonb_array_length(extra->'topics')>50 then raise exception 'Invalid topics' using errcode='22023'; end if;
   for topic in select value from jsonb_array_elements(extra->'topics') loop
    if jsonb_typeof(topic) is distinct from 'object' or jsonb_typeof(topic->'title') is distinct from 'string' or btrim(topic->>'title')='' or length(topic->>'title')>160
     or (topic ? 'bankId' and jsonb_typeof(topic->'bankId') not in ('string','null')) or length(coalesce(topic->>'bankId',''))>200 then raise exception 'Invalid topic' using errcode='22023'; end if;
    if coalesce(topic->'pageStart','null'::jsonb)='null'::jsonb and coalesce(topic->'pageEnd','null'::jsonb)='null'::jsonb then continue; end if;
    if jsonb_typeof(topic->'pageStart') is distinct from 'number' or jsonb_typeof(topic->'pageEnd') is distinct from 'number'
      or topic->>'pageStart' !~ '^[0-9]{1,4}$' or topic->>'pageEnd' !~ '^[0-9]{1,4}$'
      or (topic->>'pageStart')::integer<1 or (topic->>'pageEnd')::integer<(topic->>'pageStart')::integer
    then raise exception 'Invalid topic pages' using errcode='22023'; end if;
   end loop;
  end if;
 end loop;
 entries:=snapshot->'items';
 for entry in select value from jsonb_array_elements(entries) loop
  if jsonb_typeof(entry) is distinct from 'object' or jsonb_typeof(entry->'dayOfWeek') is distinct from 'number'
   or (entry->>'dayOfWeek') !~ '^[0-6]$' or target_week_start+(entry->>'dayOfWeek')::integer<today
   or jsonb_typeof(entry->'durationMinutes') is distinct from 'number' or (entry->>'durationMinutes') !~ '^[0-9]{1,3}$'
   or (entry->>'durationMinutes')::integer not between 15 and 720
   or jsonb_typeof(entry->'subject') is distinct from 'string' or btrim(entry->>'subject')='' or length(entry->>'subject')>100
   or jsonb_typeof(entry->'chapter') is distinct from 'string' or length(entry->>'chapter')>160
   or jsonb_typeof(entry->'details') is distinct from 'string' or length(entry->>'details')>500
   or jsonb_typeof(entry->'activityType') is distinct from 'string'
  then raise exception 'Invalid planner activity' using errcode='22023'; end if;
  subject:=btrim(entry->>'subject');activity:=entry->>'activityType';track:=coalesce(entry->>'preparationTrack','konkur');publisher:=nullif(btrim(coalesce(entry->>'recommendedPublisher','')),'');
  if activity not in ('lesson','textbook_reading','notes','practice_tests','class','offline_class','exam','exam_analysis','exam_troubleshooting','simulation_exam','review','homework','summary','other','external_simulation_exam','makeup')
   or (entry ? 'preparationTrack' and jsonb_typeof(entry->'preparationTrack') not in ('string','null'))
   or (entry ? 'recommendedPublisher' and jsonb_typeof(entry->'recommendedPublisher') not in ('string','null'))
   or track not in ('konkur','final_exam') or (publisher is not null and (length(publisher)>80 or publisher ~ '[[:cntrl:]]' or track<>'konkur' or activity not in ('lesson','practice_tests','review','homework')))
   or (entry->'examYear' is not null and entry->'examYear'<>'null'::jsonb)
  then raise exception 'Invalid activity settings' using errcode='22023'; end if;
  if entry->'sourceGrade' is null or entry->'sourceGrade'='null'::jsonb then item_grade:=null;
  elsif jsonb_typeof(entry->'sourceGrade')='number' and entry->>'sourceGrade' in ('9','10','11','12') then item_grade:=(entry->>'sourceGrade')::integer;
  else raise exception 'Invalid activity grade' using errcode='22023'; end if;
  if activity='practice_tests' then
   if jsonb_typeof(entry->'targetTestCount') is distinct from 'number' or (entry->>'targetTestCount') !~ '^[0-9]{1,4}$' or (entry->>'targetTestCount')::integer not between 1 and 5000 then raise exception 'Invalid target test count' using errcode='22023'; end if;
  elsif entry->'targetTestCount' is distinct from 'null'::jsonb then raise exception 'Invalid target test count' using errcode='22023'; end if;
  if activity in ('makeup','external_simulation_exam') then
   if (activity='makeup' and subject<>'باکس جبرانی') or (activity='external_simulation_exam' and (subject not like 'آزمون شبیه‌ساز · %' or length(substr(subject,length('آزمون شبیه‌ساز · ')+1)) not between 2 and 60 or substr(subject,length('آزمون شبیه‌ساز · ')+1)<>btrim(substr(subject,length('آزمون شبیه‌ساز · ')+1)) or subject ~ '[[:cntrl:]]'))
    or coalesce(entry->>'chapter','')<>'' or item_grade is not null or track<>'konkur' or publisher is not null
   then raise exception 'Invalid special activity' using errcode='22023'; end if;
  elsif track='final_exam' then
   if item_grade is null or (not (coalesce(catalog->'finals'->field_key->item_grade::text,'[]'::jsonb) ? btrim(entry->>'subject'))
    and not (item_grade=9 and btrim(entry->>'subject')='تفکر و سبک زندگی' and exists (
     select 1 from public.weekly_plan_items old_item join public.weekly_plans old_plan on old_plan.id=old_item.plan_id
     where old_plan.id=target_plan_id and old_plan.student_id=target_student_id and old_plan.counselor_id=(select auth.uid())
      and old_item.subject=btrim(entry->>'subject') and old_item.id::text in (entry->>'id',entry->>'sourceItemId')
    ))) then raise exception 'Invalid school subject' using errcode='22023'; end if;
  elsif item_grade=9 and (subject<>'هوش و استعداد تحلیلی' or publisher is not null) then raise exception 'Invalid grade nine activity' using errcode='22023'; end if;
 end loop;
end; $function$;

CREATE OR REPLACE FUNCTION private.planner_validate_review_setting()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r jsonb;
begin
 r:=new.data->'review';
 if r is null then return new; end if;
 if jsonb_typeof(r) is distinct from 'object'
  or jsonb_typeof(r->'kind') is distinct from 'string'
  or r->>'kind' not in ('general','specialist')
  or jsonb_typeof(r->'reading') is distinct from 'boolean'
  or jsonb_typeof(r->'practice') is distinct from 'boolean'
  or not ((r->>'reading')::boolean or (r->>'practice')::boolean)
  or (select count(*) from jsonb_object_keys(r)) <> 4
  or not coalesce((jsonb_typeof(r->'offset')='number' and r->>'offset' in ('3','7','30'))
       or (jsonb_typeof(r->'schedule')='string' and r->>'schedule'='spaced4'),false)
 then raise exception 'Invalid review setting' using errcode='22023';end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.prevent_plan_item_overlap()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare owner_plan public.weekly_plans%rowtype;
begin
  select * into owner_plan from public.weekly_plans where id = new.plan_id;
  if not found or owner_plan.status not in ('draft'::public.content_status, 'published'::public.content_status) then return new; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(owner_plan.student_id::text,73033));
  if exists (
    select 1 from public.weekly_plans p
    where p.student_id = owner_plan.student_id and p.id <> owner_plan.id
      and p.status in ('draft'::public.content_status, 'published'::public.content_status)
      and p.week_start > owner_plan.week_start and p.week_start <= owner_plan.week_start + 6
      and owner_plan.week_start + new.day_of_week >= p.week_start
  ) then raise exception 'Plan activity overlaps a newer plan' using errcode='23P01'; end if;
  return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.prevent_plan_window_overlap()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.status not in ('draft'::public.content_status, 'published'::public.content_status) then return new; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.student_id::text,73033));
  if TG_OP = 'UPDATE' and new.student_id = old.student_id and new.week_start = old.week_start
    and old.status in ('draft'::public.content_status, 'published'::public.content_status) then
    return new;
  end if;
  if exists (
    select 1 from public.weekly_plans p
    where p.student_id = new.student_id and p.id <> new.id
      and p.status in ('draft'::public.content_status, 'published'::public.content_status)
      and p.week_start <= new.week_start + 6 and p.week_start + 6 >= new.week_start
      and (
        p.week_start = new.week_start
        or (p.week_start < new.week_start and exists (
          select 1 from public.weekly_plan_items i
          where i.plan_id = p.id and p.week_start + i.day_of_week >= new.week_start
        ))
        or (p.week_start > new.week_start and exists (
          select 1 from public.weekly_plan_items i
          where i.plan_id = new.id and new.week_start + i.day_of_week >= p.week_start
        ))
      )
  ) then raise exception 'Plan overlaps a day with an existing activity' using errcode='23P01'; end if;
  return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.protect_completed_plan_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  -- Leave trusted maintenance and account-deletion cascades untouched.
  if (select private.current_user_role()) = 'counselor'::public.app_role
    and exists (select 1 from public.weekly_plan_item_completions c where c.item_id = old.id) then
    if TG_OP = 'DELETE' then
      raise exception 'Completed plan activity cannot be changed or removed' using errcode = 'PZ001';
    end if;
    if (new.plan_id, new.day_of_week, new.start_time, new.duration_minutes,
       new.subject, new.chapter, new.activity_type, new.target_test_count,
       new.details, new.source_grade, new.preparation_track, new.exam_year,
       new.recommended_publisher) is distinct from
      (old.plan_id, old.day_of_week, old.start_time, old.duration_minutes,
       old.subject, old.chapter, old.activity_type, old.target_test_count,
       old.details, old.source_grade, old.preparation_track, old.exam_year,
       old.recommended_publisher)
    then
      raise exception 'Completed plan activity cannot be changed or removed' using errcode = 'PZ001';
    end if;
  end if;
  if TG_OP = 'DELETE' then return old; end if;
  return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.protect_completed_routines()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare c record; r jsonb; old_r jsonb; subject text; details text; duration_key text;
begin
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended((case when tg_op='INSERT' then new.student_id else old.student_id end)::text,73033)) then
  raise exception 'Student plan is busy; retry' using errcode='40001';
 end if;
 if tg_op='UPDATE' and new.student_id is distinct from old.student_id and not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(new.student_id::text,73033)) then
  raise exception 'Student plan is busy; retry' using errcode='40001';
 end if;
 if tg_op<>'DELETE' and new.status='published' and exists (
  select 1 from public.weekly_plans older join public.weekly_plan_routine_completions tick on tick.plan_id=older.id
  where older.id<>new.id and older.student_id=new.student_id and older.status='published'
    and older.week_start<new.week_start and older.week_start+tick.day_of_week>=new.week_start
 ) then raise exception 'A completed routine would be hidden by the new plan' using errcode='PZ003'; end if;
 if tg_op='INSERT' then return new; end if;
 for c in select * from public.weekly_plan_routine_completions where plan_id=old.id loop
  if tg_op='DELETE' then raise exception 'Completed routine is protected' using errcode='PZ003'; end if;
  if new.student_id is distinct from old.student_id or new.week_start is distinct from old.week_start or new.status is distinct from 'published'::public.content_status then
   raise exception 'Completed routine is protected' using errcode='PZ003';
  end if;
  select value into r from jsonb_array_elements(new.routines) value where value->>'dayOfWeek'=c.day_of_week::text limit 1;
  subject:=coalesce(r->>case when c.slot=1 then 'subject' else 'secondSubject' end,'');
  details:=coalesce(r->>case when c.slot=1 then 'details' else 'secondDetails' end,'');
  if subject is distinct from c.subject or details is distinct from c.details then raise exception 'Completed routine is protected' using errcode='PZ003'; end if;
  select value into old_r from jsonb_array_elements(old.routines) value where value->>'dayOfWeek'=c.day_of_week::text limit 1;
  duration_key:=case when c.slot=1 then 'durationMinutes' else 'secondDurationMinutes' end;
  if nullif(r->duration_key,'null'::jsonb) is distinct from nullif(old_r->duration_key,'null'::jsonb) then
    raise exception 'Completed routine is protected' using errcode='PZ003';
  end if;
 end loop;
 if tg_op='DELETE' then return old; end if;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.protect_counselor_approval()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if tg_op='INSERT' and coalesce((select private.current_user_role()),'student'::public.app_role)<>'admin'::public.app_role then new.approval_status:='pending';
 elsif tg_op='UPDATE' and new.approval_status is distinct from old.approval_status and coalesce((select private.current_user_role()),'student'::public.app_role)<>'admin'::public.app_role then raise exception 'Only administrators can review counselor applications'; end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.protect_profile_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if new.role is distinct from old.role then
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
  if exists(select 1 from private.super_admins where user_id=old.id) then raise exception 'Super administrator accounts are protected' using errcode='42501'; end if;
  if (new.role in ('admin','content_manager') or old.role in ('admin','content_manager')) and not private.is_super_admin() then raise exception 'Super administrator required' using errcode='42501'; end if;
 end if;
 return new;
end; $function$;

CREATE OR REPLACE FUNCTION private.registration_search_phone(value text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select case when digits like '00989%' then '0' || pg_catalog.substr(digits,5)
    when digits like '989%' then '0' || pg_catalog.substr(digits,3)
    else digits end
  from (select pg_catalog.regexp_replace(pg_catalog.translate(coalesce(value,''),
    '۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩','01234567890123456789'),'[^0-9]','','g') as digits) normalized;
$function$;

CREATE OR REPLACE FUNCTION private.renewal_may_upload()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='student' and p.registration_status in ('active','disabled'))
   and not exists(select 1 from private.student_account_blocks where student_id=(select auth.uid()))
   and exists(select 1 from auth.users where id=(select auth.uid()) and (email_confirmed_at is not null or phone_confirmed_at is not null))
   and exists(select 1 from private.renewal_quotes q where q.student_id=(select auth.uid()) and q.expires_at>now());
$function$;

CREATE OR REPLACE FUNCTION private.renewal_receipt_unused(target_path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select not exists(select 1 from private.student_renewal_requests where receipt_path=target_path);
$function$;

CREATE OR REPLACE FUNCTION private.require_planner_draft_access(target_student_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
    or not exists (select 1 from public.counselor_profiles cp where cp.user_id = (select auth.uid()) and cp.approval_status = 'approved')
    or not exists (select 1 from public.counselor_students cs where cs.counselor_id = (select auth.uid()) and cs.student_id = target_student_id)
    or not exists (select 1 from public.profiles p where p.id = target_student_id and p.role = 'student' and p.registration_status = 'active')
  then raise exception 'Student not available' using errcode = '42501'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION private.require_planner_preset_access()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
  or not exists(select 1 from public.counselor_profiles cp where cp.user_id=(select auth.uid()) and cp.approval_status='approved')
 then raise exception 'Approved counselor required' using errcode='42501'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION private.require_planner_review_access(target_student_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid());
begin
 if not exists(select 1 from public.profiles where id=target_student_id and role='student' and registration_status='active')
   or not coalesce((me=target_student_id and (select private.current_user_role())='student'::public.app_role)
     or ((select private.current_user_role())='counselor'::public.app_role
       and exists(select 1 from public.counselor_profiles where user_id=me and approval_status='approved')
       and exists(select 1 from public.counselor_students where counselor_id=me and student_id=target_student_id)),false)
 then raise exception 'Student not available' using errcode='42501'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION private.require_renewal_access()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role
   or not exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='student' and p.registration_status in ('active','disabled'))
   or exists(select 1 from private.student_account_blocks where student_id=(select auth.uid()))
   or not exists(select 1 from auth.users where id=(select auth.uid()) and (email_confirmed_at is not null or phone_confirmed_at is not null))
 then raise exception 'Renewal unavailable' using errcode='42501';end if;
end;$function$;

CREATE OR REPLACE FUNCTION private.reset_role_after_counselor_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  update public.profiles
  set role = 'student', updated_at = now()
  where id = old.user_id and role <> 'admin';
  return old;
end;
$function$;

CREATE OR REPLACE FUNCTION private.save_designer_exam_with_window(target_exam_id uuid, target_title text, target_description text, target_audience exam_audience, target_starts_at timestamp with time zone, target_status content_status, target_booklets jsonb, target_exam_field text DEFAULT NULL::text, target_start_window_ends_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid;
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
 then raise exception 'Only exam designers can manage exams' using errcode='42501'; end if;
 if target_start_window_ends_at is not null and
 (target_starts_at is null or target_start_window_ends_at<=target_starts_at
 or (target_start_window_ends_at at time zone 'Asia/Tehran')::date<>(target_starts_at at time zone 'Asia/Tehran')::date)
 then raise exception 'Invalid floating start window'; end if;
 if target_exam_id is not null then
 if exists(select 1 from public.exam_sessions where exam_id=target_exam_id) then
 raise exception 'An exam with started sessions cannot be edited'; end if;
 -- Clear a previous window before changing dates; any subsequent error rolls this back.
 update public.exams set start_window_ends_at=null where id=target_exam_id and counselor_id=(select auth.uid());
 end if;
 saved:=public.save_exam(target_exam_id,target_title,target_description,target_audience,
 target_starts_at,target_status,target_booklets,target_exam_field);
 update public.exams set start_window_ends_at=target_start_window_ends_at where id=saved;
 return saved;
end $function$;

CREATE OR REPLACE FUNCTION private.set_weekly_routine_progress_internal(target_plan_id uuid, target_day integer, target_slot integer, target_subject text, target_details text, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid()); p public.weekly_plans%rowtype; r jsonb; v_subject text; v_details text;
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role
   or not exists(select 1 from public.profiles where id=me and registration_status='active') then
   raise exception 'Active student required' using errcode='42501';
 end if;
 if target_plan_id is null or target_day is null or target_day not between 0 and 6 or target_slot is null or target_slot not in (1,2)
    or target_subject is null or target_details is null or target_completed is null then raise exception 'Invalid routine' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text,73033));
 select * into p from public.weekly_plans where id=target_plan_id and student_id=me and status='published' for update;
 if not found or p.week_start + target_day > timezone('Asia/Tehran',now())::date then raise exception 'Routine unavailable' using errcode='42501'; end if;
 -- A newer published plan takes over shared dates, but a draft does not.
 if exists(select 1 from public.weekly_plans newer where newer.student_id=me and newer.status='published' and newer.id<>p.id and newer.week_start>p.week_start and newer.week_start<=p.week_start+target_day) then
   raise exception 'Routine superseded' using errcode='40001';
 end if;
 select value into r from jsonb_array_elements(p.routines) value where value->>'dayOfWeek'=target_day::text limit 1;
 v_subject := coalesce(r->>case when target_slot=1 then 'subject' else 'secondSubject' end,'');
 v_details := coalesce(r->>case when target_slot=1 then 'details' else 'secondDetails' end,'');
 if (btrim(v_subject)='' and btrim(v_details)='') or v_subject is distinct from target_subject or v_details is distinct from target_details then
   raise exception 'Routine changed; reload' using errcode='40001';
 end if;
 if exists(select 1 from public.weekly_plan_routine_completions c where c.plan_id=p.id and c.day_of_week=target_day and c.slot=target_slot and (c.subject is distinct from v_subject or c.details is distinct from v_details)) then
  raise exception 'Routine completion conflicts with plan' using errcode='40001';
 end if;
 if target_completed then
  insert into public.weekly_plan_routine_completions(plan_id,student_id,day_of_week,slot,subject,details)
  values(p.id,me,target_day,target_slot,v_subject,v_details) on conflict(plan_id,day_of_week,slot) do nothing;
 else
  delete from public.weekly_plan_routine_completions where plan_id=p.id and student_id=me and day_of_week=target_day and slot=target_slot;
 end if;
end; $function$;

CREATE OR REPLACE FUNCTION private.student_can_access_exam(target_exam_id uuid, target_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.exams e join public.profiles p on p.id=target_student_id
 where e.id=target_exam_id and e.status='published' and p.role='student' and p.registration_status='active'
 and (case when e.explicit_students then
   exists(select 1 from public.exam_students s where s.exam_id=e.id and s.student_id=p.id)
   or exists(select 1 from public.weekly_plan_items i join public.weekly_plans wp on wp.id=i.plan_id
      where i.linked_exam_id=e.id and wp.student_id=p.id and wp.status='published'
        and i.activity_type::text='exam')
 else exists(select 1 from public.counselor_students a where a.student_id=p.id and (e.audience='all_assigned_students' or a.counselor_id=e.counselor_id)) end));
$function$;

CREATE OR REPLACE FUNCTION private.student_has_submitted_exam(target_exam_id uuid, target_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select target_student_id=(select auth.uid()) and private.student_services_active(target_student_id) and exists(select 1 from public.exams e join public.exam_attempts a on a.exam_id=e.id where e.id=target_exam_id and e.status='published' and a.student_id=target_student_id and a.submitted_at is not null); $function$;

CREATE OR REPLACE FUNCTION private.student_renewal_state(target_student uuid)
 RETURNS TABLE(plans_since integer, state text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 with c as (
  select greatest(
   coalesce((select r.approved_at from public.student_registrations r where r.student_id=target_student),'-infinity'::timestamptz),
   coalesce((select max(q.reviewed_at) from private.student_renewal_requests q where q.student_id=target_student and q.status='reviewed'),'-infinity'::timestamptz),
  coalesce((select max(e.occurred_at) from private.student_service_events e where e.student_id=target_student and e.event_type in ('plan_review_continued','resumed','course_resumed','course_activated')),'-infinity'::timestamptz)
  ) as start_at
 ), n as (
  select count(*)::int as k from public.weekly_plans w, c
  where w.student_id=target_student and w.status='published' and w.created_at>=c.start_at
 )
 select n.k,
  case
   when exists(select 1 from public.counselor_students cs join private.renewal_exempt_counselors x on x.counselor_id=cs.counselor_id where cs.student_id=target_student and not exists (select 1 from private.renewal_exempt_student_overrides o where o.student_id=cs.student_id)) then 'ok'
   when exists(select 1 from private.student_renewal_requests q where q.student_id=target_student and q.status='pending') then 'pending'
   when n.k>=4 then 'due'
   when exists(select 1 from private.student_renewal_requests q where q.student_id=target_student and q.status='reviewed') then 'renewed'
   else 'ok'
  end
 from n;
$function$;

CREATE OR REPLACE FUNCTION private.student_report_available(target_exam_id uuid, target_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.student_has_submitted_exam(target_exam_id,target_student_id)
  and exists(select 1 from public.exams e where e.id=target_exam_id and e.mode='booklet');
$function$;

CREATE OR REPLACE FUNCTION private.student_services_active(target_student_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from public.profiles p where p.id=target_student_id and p.role='student' and p.registration_status='active'); $function$;

CREATE OR REPLACE FUNCTION private.study_budget_access(target_student uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select case
  when target_student is null or (select auth.uid()) is null then null
  when target_student = (select auth.uid())
   and (select private.current_user_role()) = 'student'::public.app_role
   and private.student_services_active(target_student)
   and not exists (select 1 from private.student_account_blocks b where b.student_id = target_student)
   then 'student'
  when private.counselor_currently_assigned(target_student) then 'counselor'
  else null end;
$function$;

CREATE OR REPLACE FUNCTION private.study_budget_catalog_rows(target_student uuid)
 RETURNS TABLE(subject text, grade smallint, chapter text, first_page integer, chapter_no numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 with s as (
  select case when p.grade = 9 then 'all' else p.study_field::text end as field,
         case when p.grade = 9 then array['9'] when p.grade between 10 and 12 then array['10','11','12'] else array[]::text[] end as grades
  from public.profiles p where p.id = target_student and p.role = 'student'
 ), e as (select max(t.edition) as edition from private.planner_topic_bank t)
 select t.subject, t.grade::smallint, t.chapter, min(t.page_start),
  case when translate(t.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') ~ '^(فصل|درس|بخش|مبحث) *[0-9]+'
   then substring(translate(t.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') from '[0-9]+')::numeric end
 from private.planner_topic_bank t, s, e
 where s.field is not null and t.edition = e.edition and t.study_field = s.field and t.grade = any(s.grades)
   and not t.hidden_from_selection
 group by t.subject, t.grade, t.chapter
 union all
 -- «زیست جانوری» (277): a cross-book biology topic placed after the grade-12 chapters.
 select 'زیست‌شناسی ۳', 12::smallint, 'زیست جانوری', null::integer, 1000::numeric
 from s where s.field = 'experimental_sciences' and '12' = any(s.grades);
$function$;

CREATE OR REPLACE FUNCTION private.submit_student_registration(payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); current_status text; full_name_value text;
 receipt text; g smallint; f public.study_field; selected_course text; selected_months smallint;
begin
 select registration_status into current_status from public.profiles where id=me and role='student' for update;
 if current_status is null or current_status='active' then raise exception 'Registration not editable';end if;
 if not exists(select 1 from auth.users where id=me and (email_confirmed_at is not null or phone_confirmed_at is not null))
 then raise exception 'Confirmed contact required';end if;
 full_name_value:=nullif(regexp_replace(btrim(coalesce(nullif(btrim(payload->>'full_name'),''),
   nullif(btrim(concat_ws(' ',nullif(btrim(payload->>'first_name'),''),nullif(btrim(payload->>'last_name'),''))),''),'')),'\s+',' ','g'),'');
 if full_name_value is null or char_length(full_name_value) not between 3 and 121 or position(' ' in full_name_value)=0
 then raise exception 'Complete full name required';end if;
 receipt:=payload->>'receipt_path';g:=nullif(payload->>'grade','')::smallint;f:=nullif(payload->>'study_field','')::public.study_field;
 if g is null or g not in (9,10,11,12) or (g=9 and f is not null) or (g<>9 and f is null)
 then raise exception 'Valid grade and study field required';end if;
 selected_course:=nullif(payload->>'course_type','');selected_months:=nullif(payload->>'course_duration_months','')::smallint;
 -- Keep legacy submissions readable, but never accept a half-filled or invalid selection.
 if (selected_course is null)<>(selected_months is null) then raise exception 'Complete course selection required';end if;
 if g=9 and (selected_course not in ('base','progress') or selected_months is null)
 then raise exception 'Ninth-grade course selection required';end if;
 if selected_course is not null and (selected_course not in ('with_exam','with_support','simple_consultant','base','vip','progress','cip')
  or selected_months not in (1,3,6,12)) then raise exception 'Invalid course selection';end if;
 if receipt is null or split_part(receipt,'/',1)<>me::text or not exists(
   select 1 from storage.objects o where o.bucket_id='registration-receipts' and o.name=receipt)
 then raise exception 'A private receipt upload is required';end if;
 insert into public.student_registrations(student_id,full_name,first_name,last_name,phone,telegram_id,grade,study_field,province,city,receipt_path,receipt_name,course_type,course_duration_months,additional_notes)
 values(me,full_name_value,nullif(btrim(payload->>'first_name'),''),nullif(btrim(payload->>'last_name'),''),
   nullif(payload->>'phone',''),nullif(payload->>'telegram_id',''),g,f,btrim(payload->>'province'),btrim(payload->>'city'),
   receipt,left(payload->>'receipt_name',150),selected_course,selected_months,coalesce(payload->>'additional_notes',''))
 on conflict(student_id) do update set full_name=excluded.full_name,first_name=excluded.first_name,last_name=excluded.last_name,
  phone=excluded.phone,telegram_id=excluded.telegram_id,grade=excluded.grade,study_field=excluded.study_field,
  province=excluded.province,city=excluded.city,receipt_path=excluded.receipt_path,receipt_name=excluded.receipt_name,
  course_type=coalesce(excluded.course_type,student_registrations.course_type),
  course_duration_months=coalesce(excluded.course_duration_months,student_registrations.course_duration_months),
  additional_notes=excluded.additional_notes,submitted_at=now();
 perform public.save_student_account_details(payload||jsonb_build_object('full_name',full_name_value));
 update public.profiles set registration_status='pending' where id=me;
end;$function$;

CREATE OR REPLACE FUNCTION private.support_notify()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare topic text;
begin
 begin
  perform realtime.send('{"changed":true}'::jsonb,'changed','nova-support:'||new.thread_id::text,false);
  select c.topic into topic from private.support_live_config c where c.id;
  perform realtime.send('{"changed":true}'::jsonb,'changed',topic,false);
 exception when others then null;
 end;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION private.support_read(tid uuid, after_id bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select jsonb_build_object('realtime_topic','nova-support:'||tid::text,'messages',coalesce((select jsonb_agg(m order by m.id) from (select id,sender,body,created_at from private.support_messages where thread_id=tid and id>after_id order by id limit 200) m),'[]'::jsonb));
$function$;

CREATE OR REPLACE FUNCTION private.sync_counselor_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if new.approval_status='approved' then update public.profiles set role='counselor',updated_at=now() where id=new.user_id;
 elsif new.approval_status='rejected' then update public.profiles set role='student',updated_at=now() where id=new.user_id and role<>'admin'; end if;
 return new;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_activate_student(target_student_id uuid, target_counselor_id uuid, expected_receipt_path text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare state text; r public.student_registrations%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 select registration_status into state from public.profiles where id=target_student_id and role='student' for update;
 if state is null then raise exception 'Student not found'; end if;
 if not exists(select 1 from public.profiles p join public.counselor_profiles c on c.user_id=p.id where p.id=target_counselor_id and p.role='counselor' and c.approval_status='approved') then raise exception 'Approved counselor required'; end if;
 select * into r from public.student_registrations where student_id=target_student_id for update;
 if state<>'active' then
  if state<>'pending' or r.student_id is null or expected_receipt_path is distinct from r.receipt_path or not exists(select 1 from storage.objects o where o.bucket_id='registration-receipts' and o.name=r.receipt_path) then raise exception 'Complete current registration and receipt required'; end if;
  update public.student_registrations set approved_at=now(),approved_by=(select auth.uid()) where student_id=target_student_id;
 end if;
 if exists(select 1 from public.counselor_students where student_id=target_student_id and counselor_id<>target_counselor_id) then raise exception 'Student already has a different counselor'; end if;
 if not exists(select 1 from public.counselor_students where student_id=target_student_id) then
 insert into public.counselor_students(counselor_id,student_id) values(target_counselor_id,target_student_id);
 end if;
 update public.profiles set registration_status='active' where id=target_student_id;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_activate_student_auto(target_student_id uuid, target_counselor_id uuid, expected_receipt_path text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare state text; receipt text;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
  select registration_status into state from public.profiles
  where id=target_student_id and role='student' for update;
  if state is null or state='active' then raise exception 'Inactive student required'; end if;
  select r.receipt_path into receipt from public.student_registrations r
  where r.student_id=target_student_id for update;
  -- Never approve a receipt uploaded/replaced after the admin opened this form.
  if receipt is distinct from nullif(expected_receipt_path, '') then
    raise exception 'Receipt changed; refresh and review again';
  end if;
  if receipt is not null then
    -- The existing receipt RPC checks pending status, the exact stored path,
    -- storage existence, approved counselor and same-counselor assignment.
    perform public.admin_activate_student(target_student_id,target_counselor_id,receipt);
  else
    -- The existing manual audit/verified-contact requirements remain enforced.
    perform public.admin_activate_student_without_receipt(target_student_id,target_counselor_id);
  end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_activate_student_with_course(target_student_id uuid, target_counselor_id uuid, expected_receipt_path text, target_course_type text, target_course_duration_months smallint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare old_course text; old_months smallint;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  if not coalesce(
    (target_course_type is null and target_course_duration_months is null) or
    (target_course_type in ('base','progress') and target_course_duration_months in (1,3,6,12)), false
  ) then raise exception 'Invalid final course selection'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
  select p.service_course_type,p.service_course_duration_months into old_course,old_months
    from public.profiles p where p.id=target_student_id and p.role='student' for update;
  perform public.admin_activate_student_auto(target_student_id,target_counselor_id,expected_receipt_path);
  update public.profiles set service_course_type=target_course_type,
    service_course_duration_months=target_course_duration_months where id=target_student_id;
  insert into private.student_service_events(student_id,admin_id,event_type,
    previous_course_type,previous_course_duration_months,new_course_type,new_course_duration_months)
  values(target_student_id,(select auth.uid()),'course_activated',old_course,old_months,
    target_course_type,target_course_duration_months);
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_activate_student_without_receipt(target_student_id uuid, target_counselor_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare state text;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
  select registration_status into state from public.profiles
  where id=target_student_id and role='student' for update;
  if state is null or state='active' then raise exception 'Inactive student required'; end if;
  if exists (select 1 from public.student_registrations
             where student_id=target_student_id and receipt_path is not null) then
    raise exception 'Submitted receipt must be reviewed before activation';
  end if;
  if not exists (select 1 from auth.users where id=target_student_id
                 and (email_confirmed_at is not null or phone_confirmed_at is not null)) then
    raise exception 'Confirmed student required';
  end if;
  if not exists(select 1 from public.student_account_details where student_id=target_student_id)
     and not exists(select 1 from public.student_registrations where student_id=target_student_id) then
    raise exception 'Complete account information required';
  end if;
  if not exists(select 1 from public.profiles p join public.counselor_profiles c on c.user_id=p.id
                where p.id=target_counselor_id and p.role='counselor' and c.approval_status='approved') then
    raise exception 'Approved counselor required';
  end if;
  if exists(select 1 from public.counselor_students
            where student_id=target_student_id and counselor_id<>target_counselor_id) then
    raise exception 'Student already has a different counselor';
  end if;
  if not exists(select 1 from public.counselor_students where student_id=target_student_id) then
    insert into public.counselor_students(counselor_id,student_id) values(target_counselor_id,target_student_id);
  end if;
  insert into public.student_manual_activations(student_id,activated_by,counselor_id,previous_status)
  values(target_student_id,(select auth.uid()),target_counselor_id,state);
  update public.profiles set registration_status='active' where id=target_student_id;
  -- No receipt or purchase approval is fabricated by the manual route.
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_assign_student_counselor(target_student_id uuid, target_counselor_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text, 73034));
  perform 1 from public.profiles
  where id=target_student_id and role='student'::public.app_role and registration_status='active'
  for update;
  if not found then raise exception 'Only an already active student can be assigned directly'; end if;
  if not exists (
    select 1 from public.profiles p join public.counselor_profiles c on c.user_id=p.id
    where p.id=target_counselor_id and p.role='counselor'::public.app_role
      and c.approval_status='approved'
  ) then raise exception 'Approved counselor required'; end if;
  if exists (select 1 from public.counselor_students where student_id=target_student_id) then
    raise exception 'Student already has a counselor';
  end if;
  insert into public.counselor_students(counselor_id,student_id)
  values(target_counselor_id,target_student_id);
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_attach_google_sheet(target_token_id uuid, target_spreadsheet_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 if target_spreadsheet_id is null or target_spreadsheet_id !~ '^[A-Za-z0-9_-]{20,200}$' then raise exception 'Invalid sheet ID';end if;
 update public.google_sheet_export_tokens set spreadsheet_id=target_spreadsheet_id where id=target_token_id and revoked_at is null and expires_at>now();
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_change_student_counselor(target_student_id uuid, expected_counselor_id uuid, target_counselor_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare old_counselor uuid; assignment_count integer; begin if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only'; end if; perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)); perform 1 from public.profiles where id=target_student_id and role='student' and registration_status='active' for update; if not found then raise exception 'Active student required'; end if; select count(*),min(counselor_id::text)::uuid into assignment_count,old_counselor from public.counselor_students where student_id=target_student_id; if assignment_count<>1 or old_counselor is distinct from expected_counselor_id then raise exception 'Counselor changed; refresh'; end if; if target_counselor_id=old_counselor then raise exception 'Choose a different counselor'; end if; if not exists(select 1 from public.profiles p join public.counselor_profiles c on c.user_id=p.id where p.id=target_counselor_id and p.role='counselor' and c.approval_status='approved') then raise exception 'Approved counselor required'; end if; update public.counselor_students set counselor_id=target_counselor_id,created_at=now() where student_id=target_student_id and counselor_id=old_counselor; insert into private.student_service_events(student_id,admin_id,event_type,previous_counselor_ids,new_counselor_id) values(target_student_id,(select auth.uid()),'reassigned',array[old_counselor],target_counselor_id); end;$function$;

CREATE OR REPLACE FUNCTION public.admin_change_student_course(target_student_id uuid, expected_course_type text, expected_course_duration_months smallint, target_course_type text, target_course_duration_months smallint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare old_course text; old_months smallint;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  if not coalesce(
    (target_course_type is null and target_course_duration_months is null) or
    (target_course_type in ('base','progress') and target_course_duration_months in (1,3,6,12)), false
  ) then raise exception 'Invalid final course selection'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
  select p.service_course_type,p.service_course_duration_months into old_course,old_months
  from public.profiles p where p.id=target_student_id and p.role='student'
    and p.registration_status='active' for update;
  if not found then raise exception 'Active student required'; end if;
  if old_course is distinct from expected_course_type
    or old_months is distinct from expected_course_duration_months then
    raise exception 'Course changed; refresh and review again';
  end if;
  if old_course is not distinct from target_course_type
    and old_months is not distinct from target_course_duration_months then
    raise exception 'Choose a different course or duration';
  end if;
  update public.profiles set service_course_type=target_course_type,
    service_course_duration_months=target_course_duration_months where id=target_student_id;
  insert into private.student_service_events(student_id,admin_id,event_type,
    previous_course_type,previous_course_duration_months,new_course_type,new_course_duration_months)
  values(target_student_id,(select auth.uid()),'course_changed',old_course,old_months,
    target_course_type,target_course_duration_months);
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_continue_student_plan_service_review(target_student_id uuid, expected_plan_count integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare current_plan_count integer; current_review_count integer;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  if expected_plan_count is null or expected_plan_count < 4 or expected_plan_count % 4 <> 0 then
    raise exception 'Plan review milestone required';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(target_student_id::text, 73034)
  );
  perform 1 from public.profiles
  where id = target_student_id
    and role = 'student'
    and registration_status = 'active'
  for update;
  if not found then raise exception 'Active student required'; end if;

  select count(*)::integer into current_plan_count
  from public.weekly_plans
  where student_id = target_student_id
    and status = 'published'::public.content_status;
  current_review_count := (current_plan_count / 4) * 4;
  if current_review_count is distinct from expected_plan_count then
    raise exception 'Published plan milestone changed; refresh';
  end if;
  if exists (
    select 1 from private.student_service_events
    where student_id = target_student_id
      and event_type = 'plan_review_continued'
      and plan_review_plan_count = expected_plan_count
  ) then
    raise exception 'Plan review already recorded; refresh';
  end if;

  insert into private.student_service_events(
    student_id, admin_id, event_type, plan_review_plan_count
  ) values (
    target_student_id, (select auth.uid()), 'plan_review_continued', expected_plan_count
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_dashboard_counts()
 RETURNS TABLE(users bigint, students bigint, counselors bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
  raise exception 'Admin only' using errcode='42501';
 end if;
 return query select count(*),count(*) filter(where p.role='student'),count(*) filter(where p.role='counselor') from public.profiles p;
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_disable_student(target_student_id uuid, expected_counselor_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare current_counselor uuid; previous_counselors uuid[]; begin if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only'; end if; perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)); perform 1 from public.profiles where id=target_student_id and role='student' and registration_status='active' for update; if not found then raise exception 'Active student required'; end if; select cs.counselor_id into current_counselor from public.counselor_students cs where cs.student_id=target_student_id order by cs.created_at desc,cs.id desc limit 1 for update; if current_counselor is distinct from expected_counselor_id then raise exception 'Counselor changed; refresh'; end if; select coalesce(array_agg(cs.counselor_id), '{}'::uuid[]) into previous_counselors from public.counselor_students cs where cs.student_id=target_student_id; delete from public.counselor_students where student_id=target_student_id; update public.profiles set registration_status='disabled' where id=target_student_id; insert into private.student_service_events(student_id,admin_id,event_type,previous_counselor_ids) values(target_student_id,(select auth.uid()),'disabled',previous_counselors); end;$function$;

CREATE OR REPLACE FUNCTION public.admin_issue_sheet_export_token(hash_value text, target_counselor_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(id uuid, scope text, expires_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 if hash_value is null or hash_value !~ '^[a-f0-9]{64}$' then raise exception 'Invalid token hash';end if;
 if target_counselor_id is not null then raise exception 'Admin-only sheet';end if;
 return query insert into public.google_sheet_export_tokens(token_hash,issued_by,subject_id,scope) values(hash_value,(select auth.uid()),coalesce(target_counselor_id,(select auth.uid())),case when target_counselor_id is null then 'admin' else 'counselor' end) returning google_sheet_export_tokens.id,google_sheet_export_tokens.scope,google_sheet_export_tokens.expires_at;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_list_sheet_export_tokens()
 RETURNS TABLE(id uuid, scope text, subject_name text, expires_at timestamp with time zone, revoked_at timestamp with time zone, spreadsheet_id text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 return query select t.id,t.scope,p.full_name,t.expires_at,t.revoked_at,t.spreadsheet_id from public.google_sheet_export_tokens t join public.profiles p on p.id=t.subject_id order by t.created_at desc;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_list_student_renewals()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'student_id',r.student_id,'full_name',p.full_name,'phone',p.phone,'grade',q.grade,'field',q.study_field,'course',q.course_type,'months',q.months,'base_price',q.base_price,'discount_percent',q.discount_percent,'payable_price',q.payable_price,'created_at',r.created_at) order by r.created_at),'[]'::jsonb) into result
 from private.student_renewal_requests r join private.renewal_quotes q on q.id=r.quote_id join public.profiles p on p.id=r.student_id
 where r.status='pending' and p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id);
 return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_list_super_admins()
 RETURNS TABLE(user_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if; return query select s.user_id from private.super_admins s; end; $function$;

CREATE OR REPLACE FUNCTION public.admin_list_users()
 RETURNS TABLE(id uuid, full_name text, role app_role, grade smallint, created_at timestamp with time zone, email text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Only administrators can list users' using errcode = '42501';
  end if;

  return query
  select
    profiles.id,
    profiles.full_name,
    profiles.role,
    profiles.grade,
    profiles.created_at,
    auth_users.email::text
  from public.profiles as profiles
  left join auth.users as auth_users on auth_users.id = profiles.id
  order by profiles.created_at desc;
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_prepare_password_recovery(target_user_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare target_email text; begin
if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
select u.email into target_email from public.profiles p join auth.users u on u.id=p.id where p.id=target_user_id;
if target_email is null then raise exception 'User not found' using errcode='42501'; end if;
if exists(select 1 from private.super_admins where user_id=target_user_id) and not private.is_super_admin() then raise exception 'Super admin required for super-administrator recovery' using errcode='42501'; end if;
perform pg_catalog.pg_advisory_xact_lock(56390217);
if exists(select 1 from private.password_recovery_requests where target_id=target_user_id and created_at>now()-interval '60 seconds') or (select count(*) from private.password_recovery_requests where actor_id=(select auth.uid()) and created_at>now()-interval '1 hour')>=10 then raise exception 'Recovery send rate limit reached'; end if;
insert into private.password_recovery_requests(actor_id,target_id) values((select auth.uid()),target_user_id); return target_email; end; $function$;

CREATE OR REPLACE FUNCTION public.admin_registration_directory_page(search_query text DEFAULT ''::text, province_filter text DEFAULT NULL::text, review_only boolean DEFAULT false, requested_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;q text;phone_query text;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 q:=pg_catalog.lower(pg_catalog.translate(pg_catalog.btrim(coalesce(search_query,'')),'يكى','یکی'));phone_query:=private.registration_search_phone(q);
 with reviews as materialized (select r.student_id,r.review_plan_count from public.admin_student_plan_service_reviews() r),candidates as materialized (
  select p.id,p.full_name,coalesce(r.phone,p.phone) as phone,case when r.student_id is not null then r.province else a.province end as province,p.registration_status,r.receipt_path,p.created_at,assignment.counselor_id,reviews.review_plan_count,exists(select 1 from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_pending,(select min(rr.created_at) from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_at
  from public.profiles p left join public.student_registrations r on r.student_id=p.id left join public.student_account_details a on a.student_id=p.id left join lateral (select cs.counselor_id from public.counselor_students cs where cs.student_id=p.id order by cs.created_at desc,cs.counselor_id limit 1) assignment on true left join reviews on reviews.student_id=p.id
  where p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id)
   and (province_filter is null or province_filter='' or (case when r.student_id is not null then r.province else a.province end)=province_filter)
   and (q='' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name,''),'يكى','یکی')),q)>0 or (phone_query<>'' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and pg_catalog.strpos(private.registration_search_phone(coalesce(r.phone,p.phone,'')),phone_query)>0) or exists(select 1 from public.counselor_students cs join public.profiles counselor on counselor.id=cs.counselor_id where cs.student_id=p.id and pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(counselor.full_name,''),'يكى','یکی')),q)>0))
 ),selected as materialized (select *, (registration_status='pending' and coalesce(receipt_path,'')<>'' and counselor_id is null) as priority from candidates where not coalesce(review_only,false) or review_plan_count is not null or renewal_pending),stats as (select count(*)::integer as total,count(*) filter(where priority)::integer as waiting,count(*) filter(where counselor_id is null)::integer as unassigned,count(*) filter(where counselor_id is not null)::integer as assigned from selected),pagination as (select *,greatest(1,(total+9)/10) as pages,least(greatest(coalesce(requested_page,1),1),greatest(1,(total+9)/10)) as page from stats),page_rows as materialized (select s.* from selected s order by s.priority desc,(s.renewal_at is not null) desc,s.renewal_at asc,s.created_at desc,s.id limit 10 offset ((select page from pagination)-1)*10),detail as (
  select s.*,p.grade,p.study_field,p.service_course_type,p.service_course_duration_months,r.receipt_name,r.course_type,r.course_duration_months,case when r.student_id is not null then r.telegram_id else a.telegram_id end as telegram_id,case when r.student_id is not null then r.city else a.city end as city,case when r.student_id is not null then r.additional_notes else a.additional_notes end as additional_notes,(r.student_id is not null or a.student_id is not null) as has_account_details,(select pg_catalog.string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students cs join public.profiles c on c.id=cs.counselor_id where cs.student_id=s.id) as counselor_name
  from page_rows s join public.profiles p on p.id=s.id left join public.student_registrations r on r.student_id=s.id left join public.student_account_details a on a.student_id=s.id
 )
 select pg_catalog.jsonb_build_object('total',pagination.total,'waiting',pagination.waiting,'unassigned',pagination.unassigned,'assigned',pagination.assigned,'page',pagination.page,'pages',pagination.pages,'review_count',(select count(*) from candidates where review_plan_count is not null or renewal_pending),'rows',coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('student_id',d.id,'full_name',d.full_name,'phone',d.phone,'telegram_id',d.telegram_id,'grade',d.grade,'study_field',d.study_field,'province',d.province,'city',d.city,'registration_status',d.registration_status,'receipt_path',d.receipt_path,'receipt_name',d.receipt_name,'counselor_name',d.counselor_name,'counselor_id',d.counselor_id,'created_at',d.created_at,'course_type',d.course_type,'course_duration_months',d.course_duration_months,'service_course_type',d.service_course_type,'service_course_duration_months',d.service_course_duration_months,'additional_notes',d.additional_notes,'has_account_details',d.has_account_details,'review_plan_count',d.review_plan_count,'renewal_pending',d.renewal_pending) order by d.priority desc,(d.renewal_at is not null) desc,d.renewal_at asc,d.created_at desc,d.id) from detail d),'[]'::jsonb)) into result from pagination;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_resume_student(target_student_id uuid, target_counselor_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only'; end if; perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)); perform 1 from public.profiles where id=target_student_id and role='student' and registration_status='disabled' for update; if not found then raise exception 'Disabled student required'; end if; if not exists(select 1 from auth.users u where u.id=target_student_id and (u.phone_confirmed_at is not null or u.email_confirmed_at is not null)) then raise exception 'Confirmed contact required'; end if; if not exists(select 1 from public.profiles p join public.counselor_profiles c on c.user_id=p.id where p.id=target_counselor_id and p.role='counselor' and c.approval_status='approved') then raise exception 'Approved counselor required'; end if; if exists(select 1 from public.counselor_students where student_id=target_student_id) then raise exception 'Unexpected counselor; refresh'; end if; insert into public.counselor_students(counselor_id,student_id) values(target_counselor_id,target_student_id); perform set_config('nova.resuming_student',target_student_id::text,true); update public.profiles set registration_status='active' where id=target_student_id; insert into private.student_service_events(student_id,admin_id,event_type,new_counselor_id) values(target_student_id,(select auth.uid()),'resumed',target_counselor_id); end;$function$;

CREATE OR REPLACE FUNCTION public.admin_resume_student_with_course(target_student_id uuid, target_counselor_id uuid, target_course_type text, target_course_duration_months smallint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare old_course text; old_months smallint;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;
  if not coalesce(
    (target_course_type is null and target_course_duration_months is null) or
    (target_course_type in ('base','progress') and target_course_duration_months in (1,3,6,12)), false
  ) then raise exception 'Invalid final course selection'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
  select p.service_course_type,p.service_course_duration_months into old_course,old_months
    from public.profiles p where p.id=target_student_id and p.role='student' for update;
  perform public.admin_resume_student(target_student_id,target_counselor_id);
  update public.profiles set service_course_type=target_course_type,
    service_course_duration_months=target_course_duration_months where id=target_student_id;
  insert into private.student_service_events(student_id,admin_id,event_type,
    previous_course_type,previous_course_duration_months,new_course_type,new_course_duration_months)
  values(target_student_id,(select auth.uid()),'course_resumed',old_course,old_months,
    target_course_type,target_course_duration_months);
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_review_student_renewal(target_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 update private.student_renewal_requests set status='reviewed',reviewed_at=now(),reviewed_by=(select auth.uid()) where id=target_request_id and status='pending';
 if not found then raise exception 'Request unavailable' using errcode='40001';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_revoke_sheet_export_token(target_token_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 update public.google_sheet_export_tokens set revoked_at=now() where id=target_token_id;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_set_user_role(target_user_id uuid, target_role app_role)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare actor_role public.app_role;current_target_role public.app_role;
begin
 select role into actor_role from public.profiles where id=(select auth.uid());
 if actor_role is distinct from 'admin'::public.app_role then raise exception 'Only administrators can change user roles';end if;
 if target_role not in ('student'::public.app_role,'counselor'::public.app_role,'exam_designer'::public.app_role,'admin'::public.app_role,'content_manager'::public.app_role,'support_agent'::public.app_role) then raise exception 'Unsupported target role';end if;
 select role into current_target_role from public.profiles where id=target_user_id for update;
 if not found then raise exception 'User not found';end if;
 if (target_role in ('admin'::public.app_role,'content_manager'::public.app_role) or current_target_role in ('admin'::public.app_role,'content_manager'::public.app_role)) and not private.is_super_admin() then raise exception 'Only super administrators can grant admin access' using errcode='42501';end if;
 if exists(select 1 from public.admin_list_super_admins() a where a.user_id=target_user_id) then raise exception 'Super administrator accounts are protected' using errcode='42501';end if;
 if target_role='counselor'::public.app_role then
  if exists(select 1 from public.counselor_profiles where user_id=target_user_id) then update public.counselor_profiles set approval_status='approved' where user_id=target_user_id;
  else insert into public.counselor_profiles(user_id,headline,approval_status,is_accepting) values(target_user_id,'مشاور نووا','approved',false);end if;
  update public.profiles set role='counselor' where id=target_user_id;
 else delete from public.counselor_profiles where user_id=target_user_id;update public.profiles set role=target_role where id=target_user_id;end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_student_plan_service_reviews()
 RETURNS TABLE(student_id uuid, published_plan_count integer, review_plan_count integer, latest_week_start date, latest_plan_updated_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;

  return query
  with published as (
    select
      p.student_id,
      count(*)::integer as plan_count,
      (count(*)::integer / 4) * 4 as review_count,
      max(p.week_start) as latest_week_start,
      max(p.updated_at) as latest_plan_updated_at
    from public.weekly_plans p
    join public.profiles student
      on student.id = p.student_id
      and student.role = 'student'
      and student.registration_status = 'active'
    where p.status = 'published'::public.content_status
    group by p.student_id
  )
  select
    published.student_id,
    published.plan_count,
    published.review_count,
    published.latest_week_start,
    published.latest_plan_updated_at
  from published
  where published.review_count >= 4
    and not exists (select 1 from public.counselor_students cs join private.renewal_exempt_counselors x on x.counselor_id=cs.counselor_id where cs.student_id=published.student_id and not exists (select 1 from private.renewal_exempt_student_overrides o where o.student_id=cs.student_id))
    and not exists (
      select 1
      from private.student_service_events event
      where event.student_id = published.student_id
        and event.event_type = 'plan_review_continued'
        and event.plan_review_plan_count = published.review_count
    )
  order by published.latest_plan_updated_at desc, published.student_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_submit_student_receipt(target_student_id uuid, expected_receipt_path text, new_receipt_path text, new_receipt_name text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare current_status text; old_receipt text; details public.student_account_details%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
  raise exception 'Admin only';
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 select registration_status into current_status from public.profiles
  where id=target_student_id and role='student' for update;
 if current_status is null or current_status='active' then raise exception 'Inactive student required'; end if;
 if not exists(select 1 from auth.users where id=target_student_id
    and (email_confirmed_at is not null or phone_confirmed_at is not null)) then
  raise exception 'Confirmed student required';
 end if;
 select receipt_path into old_receipt from public.student_registrations
  where student_id=target_student_id for update;
 if old_receipt is distinct from nullif(expected_receipt_path,'') then
  raise exception 'Receipt changed; refresh and review again';
 end if;
 if new_receipt_path is null or new_receipt_path !~
    ('^'||target_student_id::text||'/[0-9a-f-]{36}\.(jpg|png|webp)$')
    or new_receipt_path=old_receipt
    or not exists(select 1 from storage.objects o
      where o.bucket_id='registration-receipts' and o.name=new_receipt_path)
    or new_receipt_name is null or char_length(new_receipt_name) not between 1 and 150 then
  raise exception 'Valid private student receipt required';
 end if;
 if old_receipt is null then
  select * into details from public.student_account_details where student_id=target_student_id;
  if not found then raise exception 'Complete account information required'; end if;
 end if;
 if exists(select 1 from public.student_registrations where student_id=target_student_id) then
  update public.student_registrations set receipt_path=new_receipt_path,
   receipt_name=new_receipt_name,submitted_at=now(),approved_at=null,approved_by=null
   where student_id=target_student_id;
 else
  -- Existing NOT NULL and CHECK constraints ensure missing details cannot be invented.
  insert into public.student_registrations
   (student_id,full_name,phone,telegram_id,grade,study_field,province,city,
    additional_notes,receipt_path,receipt_name)
  values (target_student_id,details.full_name,details.phone,details.telegram_id,
    details.grade,details.study_field,details.province,details.city,
    details.additional_notes,new_receipt_path,new_receipt_name);
 end if;
 update public.profiles set registration_status='pending' where id=target_student_id;
 insert into private.admin_receipt_uploads(student_id,admin_id,receipt_path,previous_receipt_path)
 values(target_student_id,(select auth.uid()),new_receipt_path,old_receipt);
 -- No activation, approval or counselor assignment here; review uses the
 -- existing admin_activate_student_auto RPC with this exact stored path.
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_submit_student_renewal_receipt(target_student_id uuid, new_receipt_path text, new_receipt_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.profiles%rowtype; monthly bigint; qid uuid; rid uuid;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 select * into s from public.profiles where id=target_student_id and role='student' and registration_status='active' for update;
 if not found then raise exception 'Active student required'; end if;
 if exists(select 1 from private.student_renewal_requests where student_id=target_student_id and status='pending') then raise exception 'Renewal receipt already pending; refresh'; end if;
 if s.service_course_type is null or s.service_course_duration_months is null then raise exception 'Assigned course required'; end if;
 if new_receipt_path is null or new_receipt_path !~ ('^'||target_student_id::text||'/renewal/[0-9a-f-]{36}\.(jpg|png|webp)$')
  or not exists(select 1 from storage.objects o where o.bucket_id='registration-receipts' and o.name=new_receipt_path)
  or new_receipt_name is null or char_length(new_receipt_name) not between 1 and 150 then raise exception 'Valid private student receipt required'; end if;
 select monthly_price into monthly from private.course_offer_settings where grade=s.grade and plan=s.service_course_type;
 insert into private.renewal_quotes(student_id,grade,study_field,course_type,months,base_price,discount_percent,payable_price)
 values(target_student_id,s.grade,s.study_field,s.service_course_type,s.service_course_duration_months,
  coalesce(monthly,0)*s.service_course_duration_months,0,coalesce(monthly,0)*s.service_course_duration_months) returning id into qid;
 insert into private.student_renewal_requests(student_id,quote_id,receipt_path,receipt_name) values(target_student_id,qid,new_receipt_path,new_receipt_name) returning id into rid;
 insert into private.admin_receipt_uploads(student_id,admin_id,receipt_path,previous_receipt_path) values(target_student_id,(select auth.uid()),new_receipt_path,null);
 return rid;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_user_directory_page(search_query text DEFAULT ''::text, requested_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb; q text; phone_query text;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Only administrators can list users' using errcode = '42501';
  end if;
  q := pg_catalog.lower(pg_catalog.translate(pg_catalog.left(pg_catalog.btrim(coalesce(search_query, '')), 120), 'يكى', 'یکی'));
  phone_query := private.registration_search_phone(q);

  with candidates as materialized (
    select p.id, p.full_name, p.role, p.grade, p.created_at, a.email::text as email
    from public.profiles p left join auth.users a on a.id = p.id
    where q = ''
      or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name, ''), 'يكى', 'یکی')), q) > 0
      or pg_catalog.strpos(pg_catalog.lower(coalesce(a.email::text, '')), q) > 0
      or (phone_query <> '' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and (
        pg_catalog.strpos(private.registration_search_phone(coalesce(p.phone, '')), phone_query) > 0
        or pg_catalog.strpos(private.registration_search_phone(coalesce(a.phone::text, '')), phone_query) > 0
      ))
  ), stats as (
    select count(*)::integer as total from candidates
  ), pagination as (
    select total, greatest(1, (total + 9) / 10) as pages,
      least(greatest(coalesce(requested_page, 1), 1), greatest(1, (total + 9) / 10)) as page
    from stats
  ), page_rows as (
    select c.* from candidates c order by c.created_at desc, c.id
    limit 10 offset ((select page from pagination) - 1) * 10
  )
  select pg_catalog.jsonb_build_object(
    'total', pagination.total, 'page', pagination.page, 'pages', pagination.pages,
    'rows', coalesce((select pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r) order by r.created_at desc, r.id) from page_rows r), '[]'::jsonb)
  ) into result from pagination;
  return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_user_directory_page_with_status(search_query text DEFAULT ''::text, requested_page integer DEFAULT 1, account_filter text DEFAULT 'all'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;q text;phone_query text;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Only administrators can list users' using errcode='42501';end if;
 if account_filter is null or account_filter not in ('all','active','blocked') then raise exception 'Invalid account filter';end if;
 q:=pg_catalog.lower(pg_catalog.translate(pg_catalog.left(pg_catalog.btrim(coalesce(search_query,'')),120),'يكى','یکی'));phone_query:=private.registration_search_phone(q);
 with candidates as materialized (
  select p.id,p.full_name,p.role,p.grade,p.created_at,a.email::text as email,exists(select 1 from private.student_account_blocks b where b.student_id=p.id) as blocked,(select b.state from private.student_account_blocks b where b.student_id=p.id) as block_state
  from public.profiles p left join auth.users a on a.id=p.id
  where (account_filter='all' or (account_filter='blocked')=exists(select 1 from private.student_account_blocks b where b.student_id=p.id))
   and (q='' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name,''),'يكى','یکی')),q)>0 or pg_catalog.strpos(pg_catalog.lower(coalesce(a.email::text,'')),q)>0 or (phone_query<>'' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and (pg_catalog.strpos(private.registration_search_phone(coalesce(p.phone,'')),phone_query)>0 or pg_catalog.strpos(private.registration_search_phone(coalesce(a.phone::text,'')),phone_query)>0)))
 ),stats as (select count(*)::integer as total from candidates),pagination as (select total,greatest(1,(total+9)/10) as pages,least(greatest(coalesce(requested_page,1),1),greatest(1,(total+9)/10)) as page from stats),page_rows as (select c.* from candidates c order by c.created_at desc,c.id limit 10 offset ((select page from pagination)-1)*10)
 select pg_catalog.jsonb_build_object('total',pagination.total,'page',pagination.page,'pages',pagination.pages,'rows',coalesce((select pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r) order by r.created_at desc,r.id) from page_rows r),'[]'::jsonb)) into result from pagination;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.archive_editorial_content(target_kind text, target_content_id uuid, expected_updated_at timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare table_name text; live jsonb; live_state text; live_updated timestamptz;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 if target_kind is null or target_kind not in ('resources','news','podcasts') or target_content_id is null or expected_updated_at is null then raise exception 'Invalid content'; end if;
 table_name:=case target_kind when 'news' then 'konkur_news' else target_kind end;
 execute format('select to_jsonb(r),r.status::text,r.updated_at from public.%I r where id=$1 for update',table_name) into live,live_state,live_updated using target_content_id;
 if live is null or live_state<>'published' or live_updated is distinct from expected_updated_at then raise exception 'Content changed; reload'; end if;
 insert into private.content_archive_events(kind,content_id,manager_id,payload) values(target_kind,target_content_id,auth.uid(),live);
 execute format('update public.%I set status=''archived'',published_at=null,updated_at=clock_timestamp() where id=$1',table_name) using target_content_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.begin_floating_exam(target_exam_id uuid)
 RETURNS TABLE(exam_id uuid, student_id uuid, started_at timestamp with time zone, expires_at timestamp with time zone, current_booklet_index integer, booklet_started_at timestamp with time zone, answers jsonb, updated_at timestamp with time zone, server_now timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  exam public.exams;
  extension public.exam_extensions;
  prior public.exam_sessions;
  stamp timestamptz;
  tied_to_extension boolean := false;
  tied_to_global boolean := false;
  window_start timestamptz;
  window_end timestamptz;
begin
  perform private.assert_floating_exam_student(target_exam_id);
  select * into exam from public.exams where id = target_exam_id for update;
  perform private.assert_floating_exam_student(target_exam_id);
  if exists (
    select 1 from public.exam_attempts attempt
    where attempt.exam_id = target_exam_id and attempt.student_id = (select auth.uid())
  ) then raise exception 'Exam has already been submitted'; end if;

  extension := private.current_exam_extension(target_exam_id, (select auth.uid()));
  select * into prior from public.exam_sessions session
  where session.exam_id = target_exam_id and session.student_id = (select auth.uid()) for update;
  stamp := clock_timestamp();
  -- Students reached through a planner box start on their own box day.
  select box.starts_at, box.ends_at into window_start, window_end
  from private.box_exam_window(target_exam_id, (select auth.uid())) box;
  window_start := coalesce(window_start, exam.starts_at);
  window_end := coalesce(window_end, exam.start_window_ends_at);

  if prior.exam_id is not null then
    tied_to_extension := extension.id is not null
      and prior.extension_id = extension.id
      and prior.extension_generation = extension.generation;
    tied_to_global := extension.id is null and prior.extension_id is null;
    if tied_to_extension or tied_to_global then
      if stamp >= prior.expires_at then raise exception 'Exam session has expired'; end if;
      return query
      select session.exam_id, session.student_id, session.started_at, session.expires_at,
        session.current_booklet_index, session.booklet_started_at, session.answers,
        session.updated_at, clock_timestamp()
      from public.exam_sessions session
      where session.exam_id = target_exam_id and session.student_id = (select auth.uid());
      return;
    end if;
    if extension.id is not null and stamp < extension.starts_at then
      raise exception 'Start window has not opened';
    end if;
    if extension.id is not null and stamp >= extension.ends_at then
      raise exception 'Start window is closed';
    end if;
    if extension.id is null then raise exception 'Exam session has expired'; end if;
    delete from public.exam_sessions
    where exam_id = target_exam_id and student_id = (select auth.uid());
  end if;

  if not exists(select 1 from public.exam_booklets booklet where booklet.exam_id = exam.id) then
    raise exception 'Exam has no booklets';
  end if;

  if extension.id is not null and stamp >= extension.starts_at and stamp < extension.ends_at then
    insert into public.exam_sessions(
      exam_id, student_id, started_at, expires_at, booklet_started_at, updated_at,
      extension_id, extension_generation
    ) values (
      exam.id, (select auth.uid()), stamp, stamp + exam.duration_minutes * interval '1 minute',
      stamp, stamp, extension.id, extension.generation
    );
  elsif window_end is not null
        and stamp >= window_start and stamp < window_end then
    insert into public.exam_sessions(
      exam_id, student_id, started_at, expires_at, booklet_started_at, updated_at
    ) values (
      exam.id, (select auth.uid()), stamp, stamp + exam.duration_minutes * interval '1 minute', stamp, stamp
    );
  elsif extension.id is not null and stamp < extension.starts_at then
    raise exception 'Start window has not opened';
  elsif window_end is not null and stamp < window_start then
    raise exception 'Start window has not opened';
  else
    raise exception 'Start window is closed';
  end if;

  return query
  select session.exam_id, session.student_id, session.started_at, session.expires_at,
    session.current_booklet_index, session.booklet_started_at, session.answers,
    session.updated_at, clock_timestamp()
  from public.exam_sessions session
  where session.exam_id = target_exam_id and session.student_id = (select auth.uid());
end;
$function$;

CREATE OR REPLACE FUNCTION public.begin_student_account_block(target uuid, should_block boolean, operation uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=auth.uid();target_role public.app_role;state_now text;
begin
 if actor is null or (select private.current_user_role()) is distinct from 'admin'::public.app_role or target is null or should_block is null or operation is null then raise exception 'Unauthorized or invalid request' using errcode='42501';end if;
 perform 1 from public.profiles where id=actor and role='admin' for share;
 if not found then raise exception 'Administrator required' using errcode='42501';end if;
 select role into target_role from public.profiles where id=target for update;
 if not found or target_role is distinct from 'student'::public.app_role then raise exception 'Only student accounts may be blocked' using errcode='23514';end if;
 select b.state into state_now from private.student_account_blocks b where b.student_id=target for update;
 if should_block then if found then return null;end if;insert into private.student_account_blocks(student_id,blocked_by,state,operation_id) values(target,actor,'blocking',operation);
 else if not found or state_now <> 'blocked' then return null;end if;update private.student_account_blocks set state='unblocking',operation_id=operation where student_id=target;end if;
 insert into private.student_account_block_events(student_id,actor_id,event,operation_id,outcome) values(target,actor,case when should_block then 'block' else 'unblock' end,operation,'started');
 return (select pg_catalog.jsonb_build_object('auth_banned_until',auth_banned_until) from private.student_account_blocks where student_id=target);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_admin_orders()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'student_name',p.full_name,'phone',p.phone,'title',o.title,'base_price',o.base_price,'discount_percent',o.discount_percent,'payable',o.payable,'created_at',o.created_at) order by o.created_at) from private.biology_orders o join public.profiles p on p.id=o.student_id where o.status='pending' and p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id)),'[]'::jsonb);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_admin_review(target_order uuid, decision text, reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 if decision not in ('approved','rejected') or (decision='rejected' and length(btrim(coalesce(reason,''))) not between 5 and 500) then raise exception 'Invalid decision';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 update private.biology_orders set status=decision,rejection_reason=case when decision='rejected' then btrim(reason) else null end,reviewed_at=now(),reviewed_by=(select auth.uid()) where id=target_order and status='pending' and exists(select 1 from public.profiles p where p.id=student_id and p.role='student') and not exists(select 1 from private.student_account_blocks b where b.student_id=biology_orders.student_id);
 if not found then raise exception 'Order unavailable' using errcode='40001';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_apply_code(target_order uuid, code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); o private.biology_orders%rowtype; p bigint;
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 if upper(btrim(coalesce(code,'')))<>'<REDACTED_STUDENT_CODE>' then return jsonb_build_object('status','invalid');end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 select * into o from private.biology_orders where id=target_order and student_id=me for update;
 if not found or o.status<>'reserved' or o.expires_at<=now() then raise exception 'Reservation expired';end if;
 select case when x.price_60 is not null and x.price_60<o.base_price then x.price_60 end into p from private.biology_notes x where x.id=o.note_id;
 p:=coalesce(p,(o.base_price*40+50)/100);
 update private.biology_orders set discount_percent=60,payable=p where id=o.id;
 return jsonb_build_object('status','ok','payable',p);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_archive(target_id uuid, target_archived boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role and not (select private.is_super_admin()) then raise exception 'Forbidden' using errcode='42501';end if;
 if target_archived is null then raise exception 'Invalid';end if;
 if target_archived then
  update private.biology_notes set archived=true,published=false,updated_at=now() where id=target_id;
 else
  update private.biology_notes set archived=false,published=(price is not null and pdf_path is not null),updated_at=now() where id=target_id;
 end if;
 if not found then raise exception 'Note unavailable';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_grant(target_student uuid, target_note uuid, target_discount smallint, target_receipt text, target_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n private.biology_notes%rowtype; pay bigint; oid uuid; me uuid:=(select auth.uid());
begin
 if not (select private.biology_desk_ok()) then raise exception 'Staff only' using errcode='42501';end if;
 if target_discount not in (0,40,60) then raise exception 'Invalid discount';end if;
 if not exists(select 1 from public.profiles p where p.id=target_student and p.role='student') then raise exception 'Student not found';end if;
 select * into n from private.biology_notes where id=target_note and price is not null and pdf_path is not null;
 if not found then raise exception 'Note unavailable';end if;
 if split_part(coalesce(target_receipt,''),'/',1)<>target_student::text or split_part(target_receipt,'/',2)<>'biology-notes'
  or target_receipt !~ '^[0-9a-f-]{36}/biology-notes/[0-9a-f-]{36}\.(jpg|png|webp)$' or length(coalesce(target_name,'')) not between 1 and 150 then raise exception 'Invalid receipt';end if;
 perform 1 from storage.objects where bucket_id='registration-receipts' and name=target_receipt for key share;
 if not found then raise exception 'Receipt unavailable';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 if exists(select 1 from private.biology_orders where student_id=target_student and note_id=target_note and status='approved') then raise exception 'Already owned' using errcode='23505';end if;
 if exists(select 1 from private.biology_orders where student_id=target_student and note_id=target_note and status='pending') then raise exception 'Pending exists' using errcode='23P01';end if;
 update private.biology_orders set status='expired' where student_id=target_student and note_id=target_note and status='reserved';
 pay:=case target_discount
  when 40 then case when n.price_40 is not null and n.price_40<n.price then n.price_40 else (n.price*60+50)/100 end
  when 60 then case when n.price_60 is not null and n.price_60<n.price then n.price_60 else (n.price*40+50)/100 end
  else n.price end;
 insert into private.biology_orders(student_id,note_id,title,base_price,discount_percent,payable,status,expires_at,receipt_path,receipt_name,reviewed_at,reviewed_by)
  values(target_student,n.id,n.title,n.price,target_discount,pay,'approved',now(),target_receipt,target_name,now(),me) returning id into oid;
 return oid;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_notes()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (select private.biology_desk_ok()) then raise exception 'Staff only' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'grade',grade,'price',price,'price_40',price_40,'price_60',price_60,'published',published,'archived',archived) order by archived, grade desc, created_at desc) from private.biology_notes where price is not null and pdf_path is not null),'[]'::jsonb);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_orders(status_filter text, page_no integer, search text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare f text:=coalesce(nullif(status_filter,''),'pending'); pg int:=greatest(0,least(coalesce(page_no,0),100000)); q text:=nullif(btrim(coalesce(search,'')),''); total bigint; rows jsonb;
begin
 if not (select private.biology_desk_ok()) then raise exception 'Staff only' using errcode='42501';end if;
 if f not in ('pending','approved','rejected','all') then raise exception 'Invalid filter';end if;
 if q is not null and length(q)>80 then q:=left(q,80);end if;
 select count(*) into total from private.biology_orders o join public.profiles p on p.id=o.student_id
  where o.status in ('pending','approved','rejected') and (f='all' or o.status=f)
   and (q is null or p.full_name ilike '%'||q||'%' or coalesce(p.phone,'') ilike '%'||q||'%' or o.title ilike '%'||q||'%');
 select coalesce(jsonb_agg(x.j order by x.k1, x.k2 desc, x.k3),'[]'::jsonb) into rows from (
  select jsonb_build_object('id',o.id,'student_id',o.student_id,'student_name',p.full_name,'phone',p.phone,'title',o.title,'base_price',o.base_price,'discount_percent',o.discount_percent,'payable',o.payable,'status',o.status,'created_at',o.created_at,'reviewed_at',o.reviewed_at,'reviewer',r.full_name,'rejection_reason',o.rejection_reason) j,
   case when o.status='pending' then 0 else 1 end k1,
   case when o.status='pending' then -extract(epoch from o.created_at) else extract(epoch from coalesce(o.reviewed_at,o.created_at)) end k2,
   o.id k3
  from private.biology_orders o join public.profiles p on p.id=o.student_id left join public.profiles r on r.id=o.reviewed_by
  where o.status in ('pending','approved','rejected') and (f='all' or o.status=f)
   and (q is null or p.full_name ilike '%'||q||'%' or coalesce(p.phone,'') ilike '%'||q||'%' or o.title ilike '%'||q||'%')
  order by k1, k2 desc, k3 offset pg*20 limit 20) x;
 return jsonb_build_object('total',coalesce(total,0),'rows',coalesce(rows,'[]'::jsonb),'pending',(select count(*) from private.biology_orders where status='pending'));
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_review(target_order uuid, decision text, reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (select private.biology_desk_ok()) then raise exception 'Staff only' using errcode='42501';end if;
 if decision not in ('approved','rejected') or (decision='rejected' and length(btrim(coalesce(reason,''))) not between 5 and 500) then raise exception 'Invalid decision';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 update private.biology_orders set status=decision,rejection_reason=case when decision='rejected' then btrim(reason) else null end,reviewed_at=now(),reviewed_by=(select auth.uid())
  where id=target_order and status='pending' and exists(select 1 from public.profiles p where p.id=student_id and p.role='student');
 if not found then raise exception 'Order unavailable' using errcode='40001';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_desk_students(search text, page_no integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare pg int:=greatest(0,least(coalesce(page_no,0),100000)); q text:=left(nullif(btrim(coalesce(search,'')),''),80); total bigint; rows jsonb;
begin
 if not (select private.biology_desk_ok()) then raise exception 'Staff only' using errcode='42501';end if;
 select count(*) into total from public.profiles p where p.role='student' and (q is null or p.full_name ilike '%'||q||'%' or coalesce(coalesce(nullif(btrim(p.phone),''),(select case when nullif(a.phone,'') is not null then '0'||right(a.phone,10) end from auth.users a where a.id=p.id)),'') ilike '%'||q||'%');
 select coalesce(jsonb_agg(x.j order by x.k1, x.k2 desc, x.id),'[]'::jsonb) into rows from (
  select p.id,
   case when exists(select 1 from private.biology_orders o where o.student_id=p.id and o.status='pending') then 0
        when exists(select 1 from private.biology_orders o where o.student_id=p.id and o.status in ('approved','rejected')) then 1 else 2 end k1,
   coalesce((select max(o.created_at) from private.biology_orders o where o.student_id=p.id and o.status in ('pending','approved','rejected')),p.created_at) k2,
   jsonb_build_object('id',p.id,'full_name',p.full_name,'phone',coalesce(nullif(btrim(p.phone),''),(select case when nullif(a.phone,'') is not null then '0'||right(a.phone,10) end from auth.users a where a.id=p.id)),'grade',p.grade,'created_at',p.created_at,
    'blocked',exists(select 1 from private.student_account_blocks b where b.student_id=p.id),
    'orders',coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'note_id',o.note_id,'title',o.title,'status',o.status,'payable',o.payable,'base_price',o.base_price,'discount_percent',o.discount_percent,'created_at',o.created_at,'rejection_reason',o.rejection_reason,'manual',o.reviewed_at=o.created_at) order by o.created_at desc) from private.biology_orders o where o.student_id=p.id and o.status in ('pending','approved','rejected')),'[]'::jsonb)) j
  from public.profiles p where p.role='student' and (q is null or p.full_name ilike '%'||q||'%' or coalesce(coalesce(nullif(btrim(p.phone),''),(select case when nullif(a.phone,'') is not null then '0'||right(a.phone,10) end from auth.users a where a.id=p.id)),'') ilike '%'||q||'%')
  order by k1, k2 desc, p.id offset pg*20 limit 20) x;
 return jsonb_build_object('total',coalesce(total,0),'rows',rows,'pending',(select count(distinct student_id) from private.biology_orders where status='pending'),'buyers',(select count(distinct student_id) from private.biology_orders where status in ('pending','approved','rejected')));
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_manage_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role and not (select private.is_super_admin()) then raise exception 'Forbidden' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'grade',grade,'cover_path',cover_path,'has_pdf',pdf_path is not null,'price',price,'published',published,'archived',archived) order by archived, created_at desc) from private.biology_notes),'[]'::jsonb);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_order_receipt(target_order uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result text;
begin
 select receipt_path into result from private.biology_orders where id=target_order and (student_id=(select auth.uid()) or (select private.biology_desk_ok()));
 if result is null then raise exception 'Receipt unavailable' using errcode='42501';end if;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_owned_pdf(target_note uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result text;
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 select n.pdf_path into result from private.biology_notes n join private.biology_orders o on o.note_id=n.id where n.id=target_note and o.student_id=(select auth.uid()) and o.status='approved';
 if result is null then raise exception 'PDF unavailable' using errcode='42501';end if;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_public_catalog()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object('remaining',greatest(0,25-(select count(*) from private.biology_orders o where o.discount_percent=40 and o.created_at>=timestamptz '2026-11-28 21:41:00+00' and (o.status='approved' or (o.student_id is not null and (o.status='pending' or (o.status='reserved' and o.expires_at>now())))))),
 'items',coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'title',n.title,'grade',n.grade,'price',n.price,'cover_path',n.cover_path) order by n.created_at,n.id) from private.biology_notes n where n.published and n.price is not null and n.pdf_path is not null),'[]'::jsonb));
$function$;

CREATE OR REPLACE FUNCTION public.biology_reserve(target_note uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); n private.biology_notes%rowtype; existing private.biology_orders%rowtype; slots bigint; discount smallint:=0; oid uuid; expiry timestamptz:=now()+interval '30 minutes';
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 update private.biology_orders set status='expired' where status='reserved' and expires_at<=now();
 select * into existing from private.biology_orders where student_id=me and status in ('reserved','pending') for update;
 if found then return jsonb_build_object('status','existing','order_id',existing.id);end if;
 select * into n from private.biology_notes where id=target_note and published and price is not null and pdf_path is not null;
 if not found then raise exception 'Note unavailable';end if;
 if exists(select 1 from private.biology_orders where student_id=me and note_id=target_note and status='approved') then raise exception 'Already owned';end if;
 select count(*) into slots from private.biology_orders where discount_percent=40 and created_at>=timestamptz '2026-11-28 21:41:00+00' and (status='approved' or (student_id is not null and (status='pending' or (status='reserved' and expires_at>now()))));
 -- One discounted purchase per student, even when they purchase other notes later.
 if slots<25 and not exists(select 1 from private.biology_orders where student_id=me and discount_percent=40 and status='approved') then discount:=40;end if;
 insert into private.biology_orders(student_id,note_id,title,base_price,discount_percent,payable,status,expires_at)
 values(me,n.id,n.title,n.price,discount,case when discount=40 and n.price_40 is not null and n.price_40<n.price then n.price_40 else (n.price*(100-discount)+50)/100 end,'reserved',expiry) returning id into oid;
 return jsonb_build_object('status','ok','order_id',oid,'expires_at',expiry);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_save_content(target_id uuid, target_title text, target_grade smallint, target_cover text, target_pdf text, target_published boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); result uuid; oldrow private.biology_notes%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501';end if;
 if length(btrim(coalesce(target_title,''))) not between 2 and 160 or target_grade not in (10,11,12) or target_published is null then raise exception 'Invalid content';end if;
 if target_id is not null then select * into oldrow from private.biology_notes where id=target_id for update; if not found then raise exception 'Note unavailable';end if;end if;
 target_cover:=coalesce(target_cover,oldrow.cover_path); target_pdf:=coalesce(target_pdf,oldrow.pdf_path);
 if target_cover is not null and target_cover is distinct from oldrow.cover_path and (split_part(target_cover,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-covers' and name=target_cover)) then raise exception 'Cover unavailable';end if;
 if target_pdf is not null and target_pdf is distinct from oldrow.pdf_path and (split_part(target_pdf,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-pdf' and name=target_pdf)) then raise exception 'PDF unavailable';end if;
 if target_id is null then insert into private.biology_notes(title,grade,cover_path,pdf_path,published) values(btrim(target_title),target_grade,target_cover,target_pdf,false) returning id into result;
 else update private.biology_notes set title=btrim(target_title),grade=target_grade,cover_path=target_cover,pdf_path=target_pdf,updated_at=now() where id=target_id returning id into result;end if;
 return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_set_price(target_id uuid, target_price bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501';end if;
 if target_price is null or target_price not between 1000 and 1000000000 then raise exception 'Invalid price';end if;
 update private.biology_notes set price=target_price,published=case when price is null then true else published end,updated_at=now() where id=target_id;
 if not found then raise exception 'Note unavailable';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_set_visibility(target_id uuid, target_published boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501'; end if;
 if target_published is null then raise exception 'Invalid visibility'; end if;
 update private.biology_notes set published=target_published,updated_at=now()
 where id=target_id and (not target_published or (price is not null and pdf_path is not null and not archived));
 if not found then raise exception 'Note unavailable or missing price or PDF'; end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_staff_preview_path(target_note uuid, target_kind text)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result text;
begin
 if ((select private.current_user_role())='content_manager'::public.app_role) is not true
    and ((select private.current_user_role())='admin'::public.app_role and (select private.is_super_admin())) is not true then
  raise exception 'Forbidden' using errcode='42501';
 end if;
 if target_kind not in ('cover','pdf') or target_kind is null then raise exception 'Invalid file';end if;
 select case when target_kind='cover' then cover_path else pdf_path end into result
 from private.biology_notes where id=target_note;
 if result is null then raise exception 'File unavailable';end if;
 return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_student_orders()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'note_id',o.note_id,'title',o.title,'base_price',o.base_price,'discount_percent',o.discount_percent,'payable',o.payable,'status',case when o.status='reserved' and o.expires_at<=now() then 'expired' else o.status end,'expires_at',o.expires_at,'rejection_reason',o.rejection_reason) order by o.created_at desc) from private.biology_orders o where o.student_id=(select auth.uid())),'[]'::jsonb);
end;$function$;

CREATE OR REPLACE FUNCTION public.biology_submit_receipt(target_order uuid, target_receipt text, target_name text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); o private.biology_orders%rowtype;
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 select * into o from private.biology_orders where id=target_order and student_id=me for update;
 if not found or o.status<>'reserved' or o.expires_at<=now() then raise exception 'Reservation expired';end if;
 if split_part(coalesce(target_receipt,''),'/',1)<>me::text or split_part(coalesce(target_receipt,''),'/',2)<>'biology-notes' or length(coalesce(target_name,'')) not between 1 and 150 then raise exception 'Invalid receipt';end if;
 perform 1 from storage.objects where bucket_id='registration-receipts' and name=target_receipt for key share;
 if not found then raise exception 'Receipt unavailable';end if;
 update private.biology_orders set status='pending',receipt_path=target_receipt,receipt_name=target_name where id=o.id;
end;$function$;

CREATE OR REPLACE FUNCTION public.claim_sms_signup_attempt(event_id text, phone_key text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if event_id is null or length(event_id) not between 1 and 200 or phone_key is null or phone_key !~ '^[0-9a-f]{64}$' then return false;end if;
 perform pg_catalog.pg_advisory_xact_lock(566954074);
 delete from private.sms_signup_attempts where created_at<now()-interval '7 days';
 if exists(select 1 from private.sms_test_attempts t where t.event_id=claim_sms_signup_attempt.event_id) then return false;end if;
 if exists(select 1 from private.sms_signup_attempts t where t.event_id=claim_sms_signup_attempt.event_id) then return false;end if;
 if (select count(*) from private.sms_signup_attempts where created_at>now()-interval '1 day')>=200
 or (select count(*) from private.sms_signup_attempts where created_at>now()-interval '1 hour')>=50
 or exists(select 1 from private.sms_signup_attempts t where t.phone_key=claim_sms_signup_attempt.phone_key and created_at>now()-interval '60 seconds')
 or (select count(*) from private.sms_signup_attempts t where t.phone_key=claim_sms_signup_attempt.phone_key and created_at>now()-interval '1 hour')>=10
 or (select count(*) from private.sms_signup_attempts t where t.phone_key=claim_sms_signup_attempt.phone_key and created_at>now()-interval '1 day')>=20 then return false;end if;
 insert into private.sms_signup_attempts(event_id,phone_key) values(claim_sms_signup_attempt.event_id,claim_sms_signup_attempt.phone_key);
 return true;
end;$function$;

CREATE OR REPLACE FUNCTION public.claim_sms_test_attempt(event_id text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if event_id is null or length(event_id)>200 or length(event_id)=0 then return false; end if; perform pg_catalog.pg_advisory_xact_lock(566954072); if (select count(*) from private.sms_test_attempts)>=5 then return false; end if; insert into private.sms_test_attempts(event_id) values(claim_sms_test_attempt.event_id) on conflict do nothing; return found; end; $function$;

CREATE OR REPLACE FUNCTION public.closed_course_fields()
 RETURNS text[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select case when exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='student' and p.registration_status in ('active','disabled'))
    then '{}'::text[]
    else coalesce((select array_agg(study_field::text order by study_field::text) from private.course_closed_fields), '{}'::text[]) end;
$function$;

CREATE OR REPLACE FUNCTION public.counselor_blocked_student_ids()
 RETURNS TABLE(student_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Counselor only' using errcode='42501';end if;
 return query select b.student_id from private.student_account_blocks b where exists(select 1 from public.counselor_students cs where cs.student_id=b.student_id and cs.counselor_id=(select auth.uid())) or exists(select 1 from public.weekly_plans wp where wp.student_id=b.student_id and wp.counselor_id=(select auth.uid()));end;$function$;

CREATE OR REPLACE FUNCTION public.counselor_cancel_exam_extension(target_exam_id uuid, target_student_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare existing public.exam_extensions;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists (
       select 1 from public.counselor_students cs
       where cs.student_id = target_student_id and cs.counselor_id = (select auth.uid())
     )
  then raise exception 'Exam extension is not available' using errcode = '42501'; end if;
  select * into existing from public.exam_extensions
  where exam_id = target_exam_id and student_id = target_student_id for update;
  if existing.id is null then raise exception 'Exam extension not found'; end if;
  if exists (
    select 1 from public.exam_sessions session
    where session.exam_id = target_exam_id and session.student_id = target_student_id
      and session.extension_id = existing.id
      and session.extension_generation = existing.generation
      and session.expires_at > now()
  ) then raise exception 'Exam extension is already in use'; end if;
  delete from public.exam_extensions where id = existing.id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.counselor_completed_plan_item_ids()
 RETURNS TABLE(item_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Only counselors can view completion flags' using errcode = '42501';
  end if;
  return query
  select c.item_id
  from public.weekly_plan_item_completions c
  join public.weekly_plan_items i on i.id = c.item_id
  join public.weekly_plans p on p.id = i.plan_id
  join public.counselor_students a on a.student_id = p.student_id
    and a.counselor_id = (select auth.uid())
  where p.counselor_id = (select auth.uid())
    and p.status = 'published'::public.content_status
    and p.week_start + i.day_of_week = timezone('Asia/Tehran', now())::date;
end; $function$;

CREATE OR REPLACE FUNCTION public.counselor_dashboard_summary()
 RETURNS TABLE(headline text, specialty text, is_accepting boolean, resources bigint, requests bigint, students bigint, plans bigint)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid());
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Counselor only' using errcode='42501'; end if;
 return query select cp.headline,cp.specialty,coalesce(cp.is_accepting,false),
  (select count(*) from public.resources r where r.author_id=me),
  (select count(*) from public.consultation_requests r where r.counselor_id=me),
  (select count(*) from public.counselor_students s where s.counselor_id=me),
  (select count(*) from public.weekly_plans p where p.counselor_id=me)
 from (select me as id) caller left join public.counselor_profiles cp on cp.user_id=caller.id;
end; $function$;

CREATE OR REPLACE FUNCTION public.counselor_plan_editor_page(page_offset integer DEFAULT 0, previous_history boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid()); result jsonb;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Counselor only' using errcode = '42501';
  end if;
  if page_offset is null or page_offset < 0 or previous_history is null then
    raise exception 'Invalid page';
  end if;

  if not previous_history then
    with selected as materialized (
      select p.id,p.student_id,p.week_start,p.title,p.notes,p.status,p.updated_at,p.routines
      from public.weekly_plans p where p.counselor_id=me
      order by p.week_start desc,p.id limit 201 offset page_offset
    ), page as materialized (select * from selected order by week_start desc,id limit 200)
    select jsonb_build_object('counselor_id',me,'has_more',(select count(*)>200 from selected),
      'plans',coalesce((select jsonb_agg(jsonb_build_object(
        'id',p.id,'student_id',p.student_id,'week_start',p.week_start,'title',p.title,'notes',p.notes,
        'status',p.status,'updated_at',p.updated_at,'routines',p.routines,
        'weekly_plan_items',coalesce((select jsonb_agg(jsonb_build_object(
          'id',i.id,'day_of_week',i.day_of_week,'duration_minutes',i.duration_minutes,
          'subject',i.subject,'chapter',i.chapter,'activity_type',i.activity_type,
          'target_test_count',i.target_test_count,'details',i.details,'sort_order',i.sort_order,
          'source_grade',i.source_grade,'preparation_track',i.preparation_track,
          'recommended_publisher',i.recommended_publisher,'exam_year',i.exam_year,'linked_exam_id',i.linked_exam_id
        )) from public.weekly_plan_items i where i.plan_id=p.id),'[]'::jsonb)
      ) order by p.week_start desc,p.id) from page p),'[]'::jsonb)) into result;
  else
    with selected as materialized (
      select p.id,p.student_id,p.counselor_id,p.week_start,p.title,p.status
      from public.weekly_plans p where p.status='published' and p.counselor_id<>me
      order by p.week_start desc,p.id limit 201 offset page_offset
    ), page as materialized (select * from selected order by week_start desc,id limit 200)
    select jsonb_build_object('counselor_id',me,'has_more',(select count(*)>200 from selected),
      'plans',coalesce((select jsonb_agg(jsonb_build_object(
        'id',p.id,'student_id',p.student_id,'counselor_id',p.counselor_id,'week_start',p.week_start,
        'title',p.title,'status',p.status,
        'weekly_plan_items',coalesce((select jsonb_agg(jsonb_build_object('day_of_week',i.day_of_week))
          from public.weekly_plan_items i where i.plan_id=p.id),'[]'::jsonb)
      ) order by p.week_start desc,p.id) from page p),'[]'::jsonb)) into result;
  end if;
  return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.counselor_renewal_statuses()
 RETURNS TABLE(student_id uuid, plans_since integer, state text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Counselor only' using errcode='42501'; end if;
 return query select a.student_id, s.plans_since, s.state
  from public.counselor_students a cross join lateral private.student_renewal_state(a.student_id) s
  where a.counselor_id=(select auth.uid());
end;$function$;

CREATE OR REPLACE FUNCTION public.counselor_select_student(target_student_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$begin raise exception 'Assignments are managed by the admin';end;$function$;

CREATE OR REPLACE FUNCTION public.counselor_set_exam_extension(target_exam_id uuid, target_student_id uuid, target_starts_at timestamp with time zone, target_ends_at timestamp with time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved_id uuid; existing public.exam_extensions;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists (
       select 1 from public.counselor_students cs
       where cs.student_id = target_student_id and cs.counselor_id = (select auth.uid())
     )
     or not private.student_services_active(target_student_id)
     or not exists (
       select 1 from public.exams exam
       where exam.id = target_exam_id and exam.status = 'published' and exam.mode = 'booklet'
         and private.student_can_access_exam(exam.id, target_student_id)
     )
     or not private.exam_extension_is_missed(target_exam_id, target_student_id)
  then raise exception 'Exam extension is not available' using errcode = '42501'; end if;

  if target_starts_at is null or target_ends_at is null
     or target_starts_at <= now() + interval '30 seconds'
     or target_ends_at <= target_starts_at
     or (target_ends_at at time zone 'Asia/Tehran')::date
        <> (target_starts_at at time zone 'Asia/Tehran')::date
  then raise exception 'Invalid exam extension window'; end if;

  select * into existing from public.exam_extensions
  where exam_id = target_exam_id and student_id = target_student_id for update;
  if existing.id is not null and exists (
    select 1 from public.exam_sessions session
    where session.exam_id = target_exam_id and session.student_id = target_student_id
      and session.extension_id = existing.id
      and session.extension_generation = existing.generation
      and session.expires_at > now()
  ) then raise exception 'Exam extension is already in use'; end if;

  insert into public.exam_extensions(
    exam_id, student_id, counselor_id, starts_at, ends_at
  ) values (
    target_exam_id, target_student_id, (select auth.uid()), target_starts_at, target_ends_at
  )
  on conflict (exam_id, student_id) do update set
    counselor_id = excluded.counselor_id,
    starts_at = excluded.starts_at,
    ends_at = excluded.ends_at,
    generation = public.exam_extensions.generation + 1,
    updated_at = now()
  returning id into saved_id;
  return saved_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.counselor_student_directory()
 RETURNS TABLE(student_id uuid, full_name text, grade smallint, study_field study_field, is_selected boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Counselor only';end if;
 return query select p.id,p.full_name,p.grade,p.study_field,true from public.profiles p join public.counselor_students a on a.student_id=p.id where a.counselor_id=(select auth.uid()) and p.role='student' and p.registration_status='active' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id) order by p.full_name;end;$function$;

CREATE OR REPLACE FUNCTION public.counselor_student_exam_history(target_student_id uuid, page_offset integer DEFAULT 0, page_size integer DEFAULT 6)
 RETURNS TABLE(exam_id uuid, title text, starts_at timestamp with time zone, duration_minutes integer, start_window_ends_at timestamp with time zone, attempt_id uuid, submitted_at timestamp with time zone, score numeric, extension_id uuid, extension_starts_at timestamp with time zone, extension_ends_at timestamp with time zone, can_extend boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists (
       select 1 from public.counselor_students cs
       where cs.student_id = target_student_id and cs.counselor_id = (select auth.uid())
     )
  then raise exception 'Student not assigned' using errcode = '42501'; end if;
  if page_offset is null or page_offset < 0 or page_offset > 10000
     or page_size is null or page_size < 1 or page_size > 6
  then raise exception 'Invalid page'; end if;

  return query
  select
    exam.id,
    exam.title,
    coalesce(box.starts_at, exam.starts_at),
    exam.duration_minutes::integer,
    coalesce(box.ends_at, exam.start_window_ends_at),
    attempt.id,
    attempt.submitted_at,
    attempt.score,
    extension.id,
    extension.starts_at,
    extension.ends_at,
    private.exam_extension_is_missed(exam.id, target_student_id)
  from public.exams exam
  left join lateral (
    select submitted.id, submitted.submitted_at, submitted.score
    from public.exam_attempts submitted
    where submitted.exam_id = exam.id and submitted.student_id = target_student_id
      and submitted.submitted_at is not null
    order by submitted.submitted_at desc, submitted.id desc
    limit 1
  ) attempt on true
  left join lateral private.box_exam_window(exam.id, target_student_id) box on true
  left join public.exam_extensions extension
    on extension.exam_id = exam.id and extension.student_id = target_student_id
  where exam.status = 'published' and exam.mode = 'booklet' and coalesce(box.starts_at, exam.starts_at) <= now()
    and (
      private.student_can_access_exam(exam.id, target_student_id)
      or exists (
        select 1 from public.exam_attempts old_attempt
        where old_attempt.exam_id = exam.id
          and old_attempt.student_id = target_student_id
          and old_attempt.submitted_at is not null
      )
    )
  order by coalesce(box.starts_at, exam.starts_at) desc, exam.id desc
  limit page_size offset page_offset;
end;
$function$;

CREATE OR REPLACE FUNCTION public.counselor_update_student_study(target_student_id uuid, target_grade smallint, target_study_field study_field)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
    or not exists(select 1 from public.counselor_profiles where user_id=(select auth.uid()) and approval_status='approved') then
  raise exception 'Approved counselor required' using errcode='42501';
 end if;
 if target_grade is null or target_grade not in (9,10,11,12)
    or (target_grade=9 and target_study_field is not null)
    or (target_grade<>9 and target_study_field is null) then
  raise exception 'Invalid student study fields' using errcode='22023';
 end if;
 -- Serialize curriculum edits with the existing plan-saving advisory lock.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 perform 1 from public.counselor_students
  where student_id=target_student_id and counselor_id=(select auth.uid()) for update;
 if not found then raise exception 'Student not assigned' using errcode='42501'; end if;
 update public.profiles set grade=target_grade,study_field=target_study_field
  where id=target_student_id and role='student' and registration_status='active';
 if not found then raise exception 'Active student required' using errcode='42501'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.course_enrollment_open()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce((select not sold_out from private.course_sale_status where singleton), false);
$function$;

CREATE OR REPLACE FUNCTION public.designer_archive_topics(target_subject text, target_chapter text)
 RETURNS TABLE(title text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can view topics' using errcode='42501'; end if;
 return query select btrim(b.title) from private.planner_topic_bank b
  where b.subject=btrim(target_subject) and b.chapter=btrim(target_chapter) and not b.hidden_from_selection
    and btrim(b.title) <> ''
  group by btrim(b.title) order by min(b.position), btrim(b.title);
end $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_archive_tags()
 RETURNS TABLE(exam_id uuid, subject text, chapter text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can view exams' using errcode='42501'; end if;
 return query
 select distinct i.linked_exam_id, nullif(btrim(i.subject),''), nullif(btrim(i.chapter),'')
 from public.weekly_plan_items i
 join public.exams e on e.id=i.linked_exam_id and e.counselor_id=(select auth.uid())
 where i.activity_type::text='exam'
 union
 select e.id, e.archive_subject, e.archive_chapter
 from public.exams e
 where e.counselor_id=(select auth.uid()) and e.archive_subject is not null;
end $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_attempt_review(target_exam_id uuid, target_attempt_id uuid)
 RETURNS TABLE(booklet_id uuid, booklet_title text, pdf_url text, explanation_pdf_url text, sort_order smallint, question_number integer, student_choice integer, correct_choice integer, answer_status text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
   or not exists(
     select 1 from public.exams e join public.exam_attempts a on a.exam_id=e.id
     where e.id=target_exam_id and e.counselor_id=(select auth.uid())
       and e.mode='booklet' and a.id=target_attempt_id and a.submitted_at is not null
   ) then raise exception 'Submitted attempt not found' using errcode='42501'; end if;
 return query
 select b.id,b.title,b.pdf_url,b.explanation_pdf_url,b.sort_order,q.number,choices.selected,choices.key,
  case when choices.selected is null then 'unanswered'
   when choices.key is null then 'ungraded'
   when choices.selected=choices.key then 'correct' else 'incorrect' end
 from public.exam_booklets b
 join public.exam_attempts a on a.exam_id=b.exam_id and a.id=target_attempt_id
 cross join lateral generate_series(b.start_question_number::integer,b.end_question_number::integer) q(number)
 cross join lateral (select
  case when (a.answers->>q.number::text) ~ '^[1-4]$' then (a.answers->>q.number::text)::integer end as selected,
  case when (b.key_answers->>q.number::text) ~ '^[1-4]$' then (b.key_answers->>q.number::text)::integer end as key
 ) choices
 where b.exam_id=target_exam_id order by b.sort_order,q.number;
end $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_attempts(target_exam_id uuid)
 RETURNS TABLE(attempt_id uuid, student_id uuid, student_name text, score numeric, correct_answers smallint, incorrect_answers smallint, unanswered_count smallint, total_questions smallint, submitted_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
   or not exists(select 1 from public.exams e where e.id=target_exam_id and e.counselor_id=(select auth.uid()) and e.mode='booklet')
 then raise exception 'Exam not found' using errcode='42501'; end if;
 return query
 select a.id,a.student_id,coalesce(nullif(btrim(p.full_name),''),'دانش‌آموز نووا'),
  a.score,a.correct_answers,a.incorrect_answers,a.unanswered_count,a.total_questions,a.submitted_at
 from public.exam_attempts a join public.profiles p on p.id=a.student_id
 where a.exam_id=target_exam_id and a.submitted_at is not null
 order by a.submitted_at desc,a.id;
end $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_box_notes()
 RETURNS TABLE(item_id uuid, note text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select b.item_id, i.details
 from public.designer_exam_boxes() b
 join public.weekly_plan_items i on i.id=b.item_id
 where i.activity_type::text='exam' and i.details is not null;
$function$;

CREATE OR REPLACE FUNCTION public.designer_exam_boxes()
 RETURNS TABLE(item_id uuid, plan_id uuid, student_id uuid, student_name text, box_date date, day_of_week smallint, week_start date, subject text, chapter text, duration_minutes smallint, linked_exam_id uuid, linked_exam_title text, linked_exam_owned boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can view exam boxes' using errcode='42501';
 end if;
 return query
 select i.id, p.id, p.student_id, coalesce(nullif(btrim(pr.full_name),''),'دانشآموز نووا'),
   (p.week_start + i.day_of_week)::date, i.day_of_week, p.week_start,
   i.subject, i.chapter, i.duration_minutes,
   i.linked_exam_id, e.title, coalesce(e.counselor_id=(select auth.uid()),false)
 from public.weekly_plan_items i
 join public.weekly_plans p on p.id=i.plan_id
 join public.profiles pr on pr.id=p.student_id
 left join public.exams e on e.id=i.linked_exam_id
 where p.status='published'
   and i.activity_type::text='exam'
   and pr.role='student'
   and pr.registration_status='active'
   and ((p.week_start + i.day_of_week) >= timezone('Asia/Tehran',now())::date or i.linked_exam_id is not null)
 order by (p.week_start + i.day_of_week), pr.full_name, i.sort_order, i.id
 limit 500;
end $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_details(target_exam_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
    or not exists(select 1 from public.exams where id=target_exam_id and counselor_id=(select auth.uid()))
 then raise exception 'Exam not found' using errcode='42501'; end if;
 return jsonb_build_object(
  'locked',exists(select 1 from public.exam_sessions where exam_id=target_exam_id) or exists(select 1 from public.exam_attempts where exam_id=target_exam_id) or exists(select 1 from public.exams where id=target_exam_id and starts_at<=now()),
  'booklets',coalesce((select jsonb_agg(to_jsonb(b) order by b.sort_order) from public.exam_booklets b where b.exam_id=target_exam_id),'[]'::jsonb),
  'students',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'full_name',p.full_name,'grade',p.grade,'study_field',p.study_field) order by p.full_name,p.id) from public.exam_students s join public.profiles p on p.id=s.student_id where s.exam_id=target_exam_id and p.role='student'
   and exists(select 1 from public.counselor_students cs join public.profiles c on c.id=cs.counselor_id and c.role='counselor' where cs.student_id=p.id)),'[]'::jsonb),
  'excluded_student_count',(select count(*) from public.exam_students s where s.exam_id=target_exam_id
   and not exists(select 1 from public.profiles p join public.counselor_students cs on cs.student_id=p.id
    join public.profiles c on c.id=cs.counselor_id and c.role='counselor'
    where p.id=s.student_id and p.role='student')),
  'box_ids',coalesce((select jsonb_agg(i.id order by i.id) from public.weekly_plan_items i where i.linked_exam_id=target_exam_id and i.activity_type::text='exam'),'[]'::jsonb)
 );
end $function$;

CREATE OR REPLACE FUNCTION public.edit_content_submission(target_submission_id uuid, content_payload jsonb, expected_version integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.content_submissions; clean jsonb;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 select * into s from public.content_submissions where id=target_submission_id for update;
 if not found or s.state<>'pending' or expected_version is null or s.version<>expected_version then raise exception 'Submission changed; reload'; end if;
 clean:=private.editorial_payload(s.kind,content_payload);
 if s.kind='podcasts' and clean->>'audio_url' is null then raise exception 'Audio required'; end if;
 update public.content_submissions set payload=clean,version=version+1,updated_at=now() where id=s.id;
 insert into private.content_review_events(submission_id,version,reviewer_id,decision,payload) values(s.id,s.version,auth.uid(),'edit',s.payload);
end; $function$;

CREATE OR REPLACE FUNCTION public.editorial_authors()
 RETURNS TABLE(author_id uuid, full_name text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 return query select distinct p.id,p.full_name from public.profiles p join public.content_submissions s on s.author_id=p.id where s.state<>'draft';
end; $function$;

CREATE OR REPLACE FUNCTION public.exam_attempts_for_counselor(target_exam_id uuid)
 RETURNS TABLE(attempt_id uuid, student_id uuid, student_name text, score numeric, correct_answers smallint, incorrect_answers smallint, unanswered_count smallint, total_questions smallint, answers jsonb, answer_pdf_url text, submitted_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not (private.counselor_can_review_exam(target_exam_id) or (select private.current_user_role())='admin') then raise exception 'Exam not found' using errcode='42501'; end if;

  return query
  select attempt.id, attempt.student_id, profile.full_name,
    attempt.score, attempt.correct_answers,
    coalesce(attempt.incorrect_answers, 0::smallint),
    coalesce(attempt.unanswered_count, 0::smallint),
    attempt.total_questions,
    attempt.answers,
    attempt.answer_pdf_url, attempt.submitted_at
  from public.exam_attempts attempt
  join public.profiles profile on profile.id = attempt.student_id
  where attempt.exam_id = target_exam_id
    and ((select private.current_user_role())='admin' or exists(select 1 from public.counselor_students a where a.student_id=attempt.student_id and a.counselor_id=(select auth.uid())))
  order by attempt.submitted_at desc;
end;
$function$;

CREATE OR REPLACE FUNCTION public.exam_booklets_for_counselor(target_exam_id uuid)
 RETURNS SETOF exam_booklets
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not (private.counselor_can_review_exam(target_exam_id) or (select private.current_user_role())='admin') then raise exception 'Exam is not available' using errcode='42501';end if;
 return query select b.* from public.exam_booklets b where b.exam_id=target_exam_id order by b.sort_order;
end $function$;

CREATE OR REPLACE FUNCTION public.exam_booklets_for_student_report(target_exam_id uuid)
 RETURNS SETOF exam_booklets
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role or not private.student_report_available(target_exam_id,(select auth.uid())) then raise exception 'Report is not available' using errcode='42501';end if;
 return query select b.* from public.exam_booklets b where b.exam_id=target_exam_id order by b.sort_order;
end $function$;

CREATE OR REPLACE FUNCTION public.finish_student_account_block(operation uuid, succeeded boolean, auth_until timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b private.student_account_blocks%rowtype;e private.student_account_block_events%rowtype;
begin
 if operation is null or succeeded is null then raise exception 'Invalid result';end if;
 select * into b from private.student_account_blocks where operation_id=operation for update;
 if not found or b.state not in ('blocking','unblocking') then raise exception 'Operation not pending';end if;
 select * into e from private.student_account_block_events where operation_id=operation and outcome='started' order by id desc limit 1;
 if not found then raise exception 'Operation audit unavailable';end if;
 insert into private.student_account_block_events(student_id,actor_id,event,operation_id,outcome) values(b.student_id,e.actor_id,e.event,operation,case when succeeded then 'succeeded' else 'uncertain' end);
 if succeeded and b.state='blocking' and (auth_until is null or auth_until<=now()) then raise exception 'Auth ban was not verified';end if;
 if not succeeded then update private.student_account_blocks set state='needs_review' where student_id=b.student_id;
 elsif b.state='blocking' then update private.student_account_blocks set state='blocked',operation_id=null,auth_banned_until=auth_until where student_id=b.student_id;
 else delete from private.student_account_blocks where student_id=b.student_id;end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.get_course_offer_settings()
 RETURNS TABLE(grade smallint, plan text, discount_percent smallint, monthly_price integer, reservation boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select o.grade,o.plan,o.discount_percent,o.monthly_price,s.reservation
  from private.course_offer_settings o cross join private.course_sale_status s
  order by o.grade,o.plan;
$function$;

CREATE OR REPLACE FUNCTION public.get_course_offer_settings_v2()
 RETURNS TABLE(grade smallint, plan text, discount_percent smallint, monthly_price integer, reservation boolean, sold_out boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select o.grade,o.plan,o.discount_percent,o.monthly_price,s.reservation,s.sold_out
  from private.course_offer_settings o cross join private.course_sale_status s
  order by o.grade,o.plan;
$function$;

CREATE OR REPLACE FUNCTION public.get_floating_exam_session(target_exam_id uuid)
 RETURNS TABLE(exam_id uuid, student_id uuid, started_at timestamp with time zone, expires_at timestamp with time zone, current_booklet_index integer, booklet_started_at timestamp with time zone, answers jsonb, updated_at timestamp with time zone, server_now timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform private.assert_floating_exam_student(target_exam_id);
 return query select s.exam_id,s.student_id,s.started_at,s.expires_at,s.current_booklet_index,s.booklet_started_at,s.answers,s.updated_at,clock_timestamp() from public.exam_sessions s where s.exam_id=target_exam_id and s.student_id=(select auth.uid());
end $function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin insert into public.profiles (id, full_name) values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', '')); return new; end; $function$;

CREATE OR REPLACE FUNCTION public.list_editorial_live(target_status text, page_number integer DEFAULT 0)
 RETURNS TABLE(kind text, content_id uuid, title text, summary text, updated_at timestamp with time zone, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 if target_status is null or target_status not in ('published','archived') or page_number is null or page_number<0 or page_number>100000 then raise exception 'Invalid filter'; end if;
 return query
 select live.kind,live.id,live.title,live.summary,live.updated_at,count(*) over()
 from (
  select 'resources'::text as kind,r.id,r.title,r.summary,r.updated_at from public.resources r where r.status::text=target_status
  union all select 'news'::text,n.id,n.title,n.summary,n.updated_at from public.konkur_news n where n.status::text=target_status
  union all select 'podcasts'::text,p.id,p.title,p.summary,p.updated_at from public.podcasts p where p.status::text=target_status
 ) live order by live.updated_at desc,live.kind,live.id limit 50 offset page_number*50;
end; $function$;

CREATE OR REPLACE FUNCTION public.manage_archived_content(target_kind text, target_content_id uuid, expected_updated_at timestamp with time zone, operation text, content_payload jsonb DEFAULT NULL::jsonb, reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare table_name text; live jsonb; s public.content_submissions; clean jsonb;
 fields text[]; assignments text; sid uuid;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 if target_kind is null or target_kind not in ('resources','news','podcasts') or target_content_id is null or expected_updated_at is null
 or operation is null or operation not in ('edit','publish','return') then raise exception 'Invalid operation'; end if;
 table_name:=case target_kind when 'news' then 'konkur_news' else target_kind end;
 -- Match author-save locking, and review's submission-before-live row lock order.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_kind||target_content_id::text,0));
 select * into s from public.content_submissions where kind=target_kind and content_id=target_content_id for update;
 execute format('select to_jsonb(r) from public.%I r where id=$1 for update',table_name) into live using target_content_id;
 if live is null or live->>'status'<>'archived' or (live->>'updated_at')::timestamptz is distinct from expected_updated_at then raise exception 'Content changed; reload'; end if;
 if operation='return' then
  if coalesce(char_length(btrim(reason)),0) not between 5 and 2000 then raise exception 'Rejection reason required (5-2000 characters)'; end if;
  if not exists(select 1 from public.profiles where id=(live->>'author_id')::uuid and role='counselor') then raise exception 'No eligible author'; end if;
  if s.id is not null and (s.author_id is distinct from (live->>'author_id')::uuid or s.state<>'published') then raise exception 'Author revision exists; review it separately'; end if;
  clean:=live;
  -- Older live records may contain plain text rather than editor JSON.
  if left(ltrim(clean->>'body'),1)<>'{' then
   clean:=clean||jsonb_build_object('body',jsonb_build_object('type','doc','content',jsonb_build_array(jsonb_build_object('type','paragraph','content',jsonb_build_array(jsonb_build_object('type','text','text',clean->>'body')))))::text);
  end if;
  clean:=private.editorial_payload(target_kind,clean);
  if s.id is null then
   insert into public.content_submissions(kind,content_id,author_id,payload,state,rejection_reason,reviewer_id,reviewed_at)
    values(target_kind,target_content_id,(live->>'author_id')::uuid,clean,'rejected',btrim(reason),auth.uid(),now()) returning id into sid;
  else
   sid:=s.id;
   update public.content_submissions set payload=clean,state='rejected',rejection_reason=btrim(reason),reviewer_id=auth.uid(),reviewed_at=now(),updated_at=clock_timestamp(),version=version+1 where id=s.id;
  end if;
  insert into private.content_review_events(submission_id,version,reviewer_id,decision,reason,payload)
   values(sid,coalesce(s.version,0),auth.uid(),'return_archived',btrim(reason),clean);
 elsif operation='edit' then
  clean:=private.editorial_payload(target_kind,content_payload);
  fields:=array['title','summary','body'];
  if target_kind in ('resources','podcasts') then fields:=fields||array['resource_type','grade','subject']; end if;
  if target_kind='news' then fields:=fields||array['source_name','source_url','source_published_at']; end if;
  if target_kind='podcasts' then fields:=fields||array['audio_url','audio_seconds']; end if;
  select string_agg(format('%I=p.%I',f,f),',') into assignments from unnest(fields) f;
  execute format('update public.%I as r set %s from jsonb_populate_record(null::public.%I,$1) p where r.id=$2',table_name,assignments,table_name) using clean,target_content_id;
 else
  -- Restore the existing stored version, including legacy plain-text bodies.
  if target_kind='podcasts' and live->>'audio_url' is null then raise exception 'Audio required'; end if;
  execute format('update public.%I set status=''published'',published_at=coalesce(published_at,now()) where id=$1',table_name) using target_content_id;
 end if;
 execute format('update public.%I set updated_at=clock_timestamp() where id=$1',table_name) using target_content_id;
 insert into private.archived_content_events(kind,content_id,manager_id,action,reason,payload)
  values(target_kind,target_content_id,auth.uid(),operation,case when operation='return' then btrim(reason) end,live);
end; $function$;

CREATE OR REPLACE FUNCTION public.my_google_sheet_links()
 RETURNS TABLE(spreadsheet_id text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 return query select distinct t.spreadsheet_id from public.google_sheet_export_tokens t where t.subject_id=(select auth.uid()) and t.scope=(select private.current_user_role())::text and t.spreadsheet_id is not null and t.revoked_at is null and t.expires_at>now();
end;$function$;

CREATE OR REPLACE FUNCTION public.normalize_weekly_plan_routines(target_routines jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare
  routine jsonb;
  key text;
  day_value smallint;
  result jsonb := '[]'::jsonb;
  seen_days smallint[] := array[]::smallint[];
begin
  if target_routines is null or jsonb_typeof(target_routines) <> 'array' then
    raise exception 'Invalid routines';
  end if;
  if jsonb_array_length(target_routines) <> 7 then
    raise exception 'Exactly seven daily routines are required';
  end if;

  for routine in select value from jsonb_array_elements(target_routines)
  loop
    if jsonb_typeof(routine) <> 'object' then
      raise exception 'Invalid routine entry';
    end if;
    day_value := (routine ->> 'dayOfWeek')::smallint;
    if day_value is null or day_value not between 0 and 6 then
      raise exception 'Invalid routine day';
    end if;
    if day_value = any(seen_days) then
      raise exception 'Duplicate routine day';
    end if;
    seen_days := array_append(seen_days, day_value);
    for key in select unnest(array['durationMinutes','secondDurationMinutes']) loop
      if routine ? key and jsonb_typeof(routine->key) <> 'null' and
        (jsonb_typeof(routine->key) <> 'number' or routine->>key !~ '^[0-9]+$' or (routine->>key)::numeric not between 1 and 1440) then
        raise exception 'Invalid routine duration' using errcode='22023';
      end if;
    end loop;
    result := result || jsonb_build_array(jsonb_build_object(
      'dayOfWeek', day_value,
      'subject', left(btrim(coalesce(routine ->> 'subject', '')), 100),
      'details', left(btrim(coalesce(routine ->> 'details', '')), 500)
    ) || case when routine ? 'secondSubject' then
      jsonb_build_object('secondSubject', left(btrim(coalesce(routine ->> 'secondSubject', '')), 100)) else '{}'::jsonb end
      || case when routine ? 'secondDetails' then
      jsonb_build_object('secondDetails', left(btrim(coalesce(routine ->> 'secondDetails', '')), 500)) else '{}'::jsonb end
      || case when routine ? 'durationMinutes' then jsonb_build_object('durationMinutes',routine->'durationMinutes') else '{}'::jsonb end
      || case when routine ? 'secondDurationMinutes' then jsonb_build_object('secondDurationMinutes',routine->'secondDurationMinutes') else '{}'::jsonb end);
  end loop;

  return (
    select jsonb_agg(value order by (value ->> 'dayOfWeek')::smallint)
    from jsonb_array_elements(result)
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.own_account_blocked()
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$select private.is_own_student_account_blocked();$function$;

CREATE OR REPLACE FUNCTION public.own_dashboard_profile()
 RETURNS TABLE(id uuid, full_name text, role app_role, grade smallint, phone text, study_field study_field, registration_status text)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select p.id,p.full_name,p.role,p.grade,p.phone,p.study_field,p.registration_status
 from public.profiles p where p.id=(select auth.uid());
$function$;

CREATE OR REPLACE FUNCTION public.performance_debug_enabled()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.is_super_admin() or (
  (select private.current_user_role()) in ('admin','content_manager')
  and exists(select 1 from private.performance_debug_access a where a.user_id=(select auth.uid()) and a.expires_at>now())
 );
$function$;

CREATE OR REPLACE FUNCTION public.planner_cancel_spaced_review(target_review_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare student uuid; r private.planner_spaced_reviews%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role or target_review_id is null then raise exception 'Counselor only' using errcode='42501';end if;
 select student_id into student from private.planner_spaced_reviews where id=target_review_id;
 if student is null then raise exception 'Review unavailable' using errcode='42501';end if;
 perform private.require_planner_draft_access(student);
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(student::text,73033));
 perform 1 from public.counselor_students where counselor_id=(select auth.uid()) and student_id=student for update;
 if not found then raise exception 'Student not available' using errcode='42501';end if;
 perform private.require_planner_draft_access(student);
 select * into r from private.planner_spaced_reviews where id=target_review_id for update;
 if not found or r.student_id<>student or r.cancelled_at is not null or r.completed_at is not null or r.due_date<timezone('Asia/Tehran',now())::date then
  raise exception 'Review is protected or no longer available' using errcode='PZ001';end if;
 update private.planner_spaced_reviews set cancelled_at=now() where id=r.id;
end;$function$;

CREATE OR REPLACE FUNCTION public.planner_delete_preset(target_id uuid, expected_revision text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform private.require_planner_preset_access();
 if target_id is null or expected_revision is null then raise exception 'Invalid preset' using errcode='22023'; end if;
 delete from private.planner_personal_presets p where p.id=target_id and p.counselor_id=(select auth.uid()) and p.revision::text=expected_revision;
 if not found then raise exception 'Preset not available or changed' using errcode='40001'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_delete_topic(target_id uuid, expected_revision text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.is_super_admin()) is not true then raise exception 'Super administrator required' using errcode='42501'; end if;
 if target_id is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then raise exception 'Invalid revision' using errcode='22023'; end if;
 delete from private.planner_topic_bank t where t.id=target_id and t.revision::text=expected_revision;
 if not found then raise exception 'Topic changed' using errcode='40001'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_discard_working_draft(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid());
begin
  perform private.require_planner_draft_access(target_student_id);
  if target_week_start is null or expected_revision is null then raise exception 'Invalid draft' using errcode='22023'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text || ':' || target_student_id::text || ':' || target_week_start::text, 73418));
  perform 1 from public.counselor_students where counselor_id = me and student_id = target_student_id for update;
  if not found then raise exception 'Student not available' using errcode='42501'; end if;
  perform private.require_planner_draft_access(target_student_id);
  delete from private.planner_working_drafts d where d.counselor_id = me and d.student_id = target_student_id
    and d.week_start = target_week_start and d.revision::text = expected_revision;
  if not found then raise exception 'Draft has changed' using errcode='40001'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_editor_available()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare signature text; routine oid;
begin
 perform private.require_planner_preset_access();
 foreach signature in array array[
  'public.planner_get_working_draft(uuid,date)',
  'public.planner_save_working_draft_checked(uuid,date,uuid,jsonb,text,timestamp with time zone)',
  'public.planner_discard_working_draft(uuid,date,text)',
  'public.planner_publish_working_draft(uuid,date,text)',
  'public.planner_get_published_extras(uuid)',
  'public.planner_list_presets(text)',
  'public.planner_save_preset(uuid,text,text,jsonb,boolean,text)',
  'public.planner_delete_preset(uuid,text)',
  'public.planner_review_week(uuid,date)',
  'public.planner_set_review_completed(uuid,integer,boolean)',
  'public.planner_set_historical_review_completed(uuid,boolean)',
  'public.planner_list_topics(text,text,text,text,text,text)',
  'public.planner_save_topic(uuid,text,text,text,text,text,text,text,text,integer,integer,integer)',
  'public.planner_delete_topic(uuid,text)',
  'public.planner_topic_history(uuid,date,integer,text,text,text)'
 ] loop
  routine:=pg_catalog.to_regprocedure(signature);
  if routine is null or not pg_catalog.has_function_privilege('authenticated',routine,'EXECUTE') then return false; end if;
 end loop;
 return true;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_get_published_extras(target_plan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare student uuid; result jsonb;
begin
 select p.student_id into student from public.weekly_plans p
 where p.id=target_plan_id and p.status='published'::public.content_status;
 if student is null then raise exception 'Plan not available' using errcode='42501'; end if;
 perform private.require_planner_review_access(student);
 select jsonb_build_object(
  'week',coalesce((select e.data from private.planner_week_extras e where e.plan_id=target_plan_id),'{}'::jsonb),
  'items',coalesce((select jsonb_object_agg(i.id::text,e.data) from public.weekly_plan_items i
    join private.planner_item_extras e on e.item_id=i.id where i.plan_id=target_plan_id),'{}'::jsonb)) into result;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_get_working_draft(target_student_id uuid, target_week_start date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
  perform private.require_planner_draft_access(target_student_id);
  if target_week_start is null then raise exception 'Invalid date' using errcode='22023'; end if;
  select jsonb_build_object('plan_id', d.plan_id, 'base_plan_updated_at', d.base_plan_updated_at,
    'snapshot', d.snapshot, 'revision', d.revision::text, 'updated_at', d.updated_at)
  into result from private.planner_working_drafts d
  where d.counselor_id = (select auth.uid()) and d.student_id = target_student_id and d.week_start = target_week_start;
  return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_list_presets(target_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 perform private.require_planner_preset_access();
 if target_kind is null or target_kind not in ('block','pattern','week') then raise exception 'Invalid preset kind' using errcode='22023'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name,'payload',p.payload,'pinned',p.pinned,
  'revision',p.revision::text,'updated_at',p.updated_at) order by p.pinned desc,p.updated_at desc,p.id),'[]'::jsonb)
 into result from private.planner_personal_presets p where p.counselor_id=(select auth.uid()) and p.kind=target_kind;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_list_topic_chapters(target_edition text, target_field text, target_grade text, target_track text, target_subject text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare role public.app_role := (select private.current_user_role()); result jsonb;
begin
 if role='counselor'::public.app_role then perform private.require_planner_preset_access();
 elsif role is distinct from 'admin'::public.app_role or (select private.is_super_admin()) is not true then raise exception 'Approved counselor or super administrator required' using errcode='42501'; end if;
 if target_edition is null or target_edition !~ '^14[0-9]{2}$' or target_field is null or target_field not in ('all','mathematics','experimental_sciences','humanities','arts','foreign_languages')
  or target_grade is null or target_grade not in ('9','10','11','12','comprehensive') or target_track is null or target_track not in ('konkur','final_exam')
  or target_subject is null or length(target_subject)>100 then raise exception 'Invalid topic selection' using errcode='22023'; end if;
 select coalesce(jsonb_agg(c.chapter order by c.first_page nulls last,
   case when translate(c.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') ~ '^(فصل|درس|بخش|مبحث) *[0-9]+'
    then substring(translate(c.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') from '[0-9]+')::numeric end nulls last,c.chapter),'[]'::jsonb) into result
 from (select t.chapter,min(t.page_start) first_page from private.planner_topic_bank t
 where t.edition=target_edition and t.study_field=target_field and t.grade=target_grade and t.preparation_track=target_track and t.subject=target_subject group by t.chapter) c;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_list_topics(target_edition text, target_field text, target_grade text, target_track text, target_subject text, target_chapter text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare role public.app_role := (select private.current_user_role()); result jsonb;
begin
 if role='counselor'::public.app_role then perform private.require_planner_preset_access();
 elsif role is distinct from 'admin'::public.app_role or (select private.is_super_admin()) is not true then raise exception 'Approved counselor or super administrator required' using errcode='42501'; end if;
 if target_edition is null or target_edition !~ '^14[0-9]{2}$' or target_field is null or target_field not in ('all','mathematics','experimental_sciences','humanities','arts','foreign_languages')
  or target_grade is null or target_grade not in ('9','10','11','12','comprehensive') or target_track is null or target_track not in ('konkur','final_exam')
  or target_subject is null or length(target_subject)>100 or target_chapter is null or length(target_chapter)>160 then raise exception 'Invalid topic selection' using errcode='22023'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'edition',t.edition,'studyField',t.study_field,'grade',t.grade,'track',t.preparation_track,
  'subject',t.subject,'chapter',t.chapter,'title',t.title,'pageStart',t.page_start,'pageEnd',t.page_end,'order',t.position,'revision',t.revision::text,'hiddenFromSelection',t.hidden_from_selection) order by t.position,t.id),'[]'::jsonb)
 into result from private.planner_topic_bank t where t.edition=target_edition and t.study_field=target_field and t.grade=target_grade
  and t.preparation_track=target_track and t.subject=target_subject and t.chapter=target_chapter
  and (role='admin'::public.app_role or not t.hidden_from_selection);
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_publish_working_draft(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d private.planner_working_drafts%rowtype;
begin
 perform private.require_planner_draft_access(target_student_id);
 if target_week_start is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then raise exception 'Invalid draft' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text || ':' || target_student_id::text || ':' || target_week_start::text,73418));
 select * into d from private.planner_working_drafts where counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update;
 if not found or d.revision::text<>expected_revision then raise exception 'Draft has changed' using errcode='40001'; end if;
 if d.plan_id is not null then perform 1 from public.weekly_plans where id=d.plan_id and counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update; end if;
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)) then raise exception 'Student plan is busy; retry publication' using errcode='40001'; end if;
 perform 1 from public.counselor_students where counselor_id=(select auth.uid()) and student_id=target_student_id for update;
 if not found then raise exception 'Student not available' using errcode='42501'; end if;
 perform private.require_planner_draft_access(target_student_id);
 perform private.planner_validate_publication(target_student_id,d.plan_id,target_week_start,d.snapshot);
 return private.planner_publish_working_draft_unvalidated(target_student_id,target_week_start,expected_revision);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_restore_hidden_topic(target_id uuid, expected_revision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved private.planner_topic_bank%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role or (select private.is_super_admin()) is not true then
  raise exception 'Super administrator required' using errcode='42501';
 end if;
 if target_id is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then
  raise exception 'Invalid revision' using errcode='22023';
 end if;
 update private.planner_topic_bank t set hidden_from_selection=false,revision=t.revision+1,updated_at=now()
 where t.id=target_id and t.revision::text=expected_revision and t.hidden_from_selection returning * into saved;
 if not found then raise exception 'Topic changed' using errcode='40001'; end if;
 return jsonb_build_object('id',saved.id,'revision',saved.revision::text);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_review_today_v2(target_student_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb; today date:=timezone('Asia/Tehran',now())::date;
begin
 perform private.require_planner_review_access(target_student_id);
 select coalesce(jsonb_agg(jsonb_build_object(
  'item_id',i.id,'plan_id',p.id,'due_date',today,'offset',(e.data->'review'->>'offset')::int,
  'subject',i.subject,'chapter',i.chapter,'topics',coalesce(e.data->'topics','[]'::jsonb),
  'review',e.data->'review','completed',v.item_id is not null
 ) order by i.subject,i.id),'[]'::jsonb) into result
 from public.weekly_plans p
 join public.weekly_plan_items i on i.plan_id=p.id
 join public.weekly_plan_item_completions c on c.item_id=i.id and c.student_id=p.student_id
 join private.planner_first_item_ticks f on f.item_id=i.id and f.student_id=p.student_id
 join private.planner_item_extras e on e.item_id=i.id
 left join private.planner_review_v2_completions v on v.item_id=i.id and v.student_id=p.student_id
 where p.student_id=target_student_id and p.status='published'::public.content_status
  and i.activity_type::text not in ('external_simulation_exam','makeup')
  and jsonb_typeof(e.data->'review')='object'
  and e.data->'review'->>'offset' in ('3','7','30')
  and (timezone('Asia/Tehran',f.first_checked_at)::date + (e.data->'review'->>'offset')::integer)=today;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_review_week(target_student_id uuid, target_week_start date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 perform private.require_planner_review_access(target_student_id);
 if target_week_start is null then raise exception 'Invalid date' using errcode='22023'; end if;
 with all_reviews as (
  select p.week_start+i.day_of_week+o.days as due_date,i.subject,i.id as source_id,o.days as review_offset,
   jsonb_build_object('item_id',i.id,'plan_id',p.id,'source_week_start',p.week_start,'source_day',i.day_of_week,
    'due_date',p.week_start+i.day_of_week+o.days,'offset',o.days,'subject',i.subject,'chapter',i.chapter,
    'topics',coalesce(e.data->'topics','[]'::jsonb),'completed',c.item_id is not null,'historical',false) as value
  from public.weekly_plans p join public.weekly_plan_items i on i.plan_id=p.id
  cross join (values (1),(3),(7)) o(days)
  left join private.planner_review_completions c on c.item_id=i.id and c.review_offset=o.days
  left join private.planner_item_extras e on e.item_id=i.id
  where p.student_id=target_student_id and p.status='published'::public.content_status
   and p.week_start between target_week_start-13 and target_week_start+5
   and i.activity_type::text not in ('exam','simulation_exam','external_simulation_exam','makeup')
   and p.week_start+i.day_of_week+o.days between target_week_start and target_week_start+6
  union all
  select h.due_date,h.subject,h.source_item_id,h.review_offset,
   jsonb_build_object('archive_id',h.id,'item_id',h.source_item_id,'due_date',h.due_date,'offset',h.review_offset,
    'subject',h.subject,'chapter',h.chapter,'topics',h.topics,'completed',h.completed,'historical',true)
  from private.planner_review_history h where h.student_id=target_student_id
   and h.due_date between target_week_start and target_week_start+6
 )
 select coalesce(jsonb_agg(value order by due_date,subject,source_id,review_offset),'[]'::jsonb) into result from all_reviews;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_save_preset(target_id uuid, target_kind text, target_name text, target_payload jsonb, target_pinned boolean, expected_revision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); saved private.planner_personal_presets%rowtype;
begin
 perform private.require_planner_preset_access();
 if target_kind is null or target_kind not in ('block','pattern','week') or target_name is null
  or char_length(btrim(target_name)) not between 1 and 120 or target_name ~ '[[:cntrl:]]'
  or target_payload is null or jsonb_typeof(target_payload)<>'object' or octet_length(target_payload::text)>200000
  or target_pinned is null or (expected_revision is not null and expected_revision !~ '^[1-9][0-9]{0,18}$')
 then raise exception 'Invalid preset' using errcode='22023'; end if;
 if target_id is null then
  if expected_revision is not null then raise exception 'Preset has changed' using errcode='40001'; end if;
  insert into private.planner_personal_presets(counselor_id,kind,name,payload,pinned)
   values(me,target_kind,btrim(target_name),target_payload,target_pinned) returning * into saved;
 else
  update private.planner_personal_presets p set name=btrim(target_name),payload=target_payload,pinned=target_pinned,
   revision=p.revision+1,updated_at=now()
  where p.id=target_id and p.counselor_id=me and p.kind=target_kind and p.revision::text=expected_revision returning * into saved;
  if not found then raise exception 'Preset not available or changed' using errcode='40001'; end if;
 end if;
 return jsonb_build_object('id',saved.id,'revision',saved.revision::text,'updated_at',saved.updated_at);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_save_topic(target_id uuid, expected_revision text, target_edition text, target_field text, target_grade text, target_track text, target_subject text, target_chapter text, target_title text, target_page_start integer, target_page_end integer, target_position integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved private.planner_topic_bank%rowtype;
begin
 if (select private.is_super_admin()) is not true then raise exception 'Super administrator required' using errcode='42501'; end if;
 if target_id is null then
  if expected_revision is not null then raise exception 'Invalid revision' using errcode='22023'; end if;
  insert into private.planner_topic_bank(edition,study_field,grade,preparation_track,subject,chapter,title,page_start,page_end,position)
  values(target_edition,target_field,target_grade,target_track,btrim(target_subject),btrim(target_chapter),btrim(target_title),target_page_start,target_page_end,target_position) returning * into saved;
 else
  if expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then raise exception 'Invalid revision' using errcode='22023'; end if;
  update private.planner_topic_bank t set edition=target_edition,study_field=target_field,grade=target_grade,preparation_track=target_track,
   subject=btrim(target_subject),chapter=btrim(target_chapter),title=btrim(target_title),page_start=target_page_start,page_end=target_page_end,
   position=target_position,revision=t.revision+1,updated_at=now() where t.id=target_id and t.revision::text=expected_revision returning * into saved;
  if not found then raise exception 'Topic changed' using errcode='40001'; end if;
 end if;
 return jsonb_build_object('id',saved.id,'revision',saved.revision::text);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_save_working_draft(target_student_id uuid, target_week_start date, target_plan_id uuid, target_snapshot jsonb, expected_revision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid()); current_draft private.planner_working_drafts%rowtype; base_time timestamptz;
begin
  perform private.require_planner_draft_access(target_student_id);
  if target_week_start is null or target_snapshot is null or jsonb_typeof(target_snapshot) <> 'object'
    or octet_length(target_snapshot::text) > 200000
    or (expected_revision is not null and expected_revision !~ '^[1-9][0-9]{0,18}$')
  then raise exception 'Invalid draft' using errcode='22023'; end if;
  -- Serialize draft creation, updates and deletion for this exact context.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text || ':' || target_student_id::text || ':' || target_week_start::text, 73418));
  -- Recheck assignment after acquiring a lock on the assignment row.
  perform 1 from public.counselor_students where counselor_id = me and student_id = target_student_id for update;
  if not found then raise exception 'Student not available' using errcode='42501'; end if;
  perform private.require_planner_draft_access(target_student_id);
  select * into current_draft from private.planner_working_drafts d
  where d.counselor_id = me and d.student_id = target_student_id and d.week_start = target_week_start for update;
  if found then
    if expected_revision is distinct from current_draft.revision::text or target_plan_id is distinct from current_draft.plan_id
    then raise exception 'Draft has changed' using errcode='40001'; end if;
    update private.planner_working_drafts d set snapshot = target_snapshot, revision = d.revision + 1, updated_at = now()
    where d.counselor_id = me and d.student_id = target_student_id and d.week_start = target_week_start
    returning * into current_draft;
  else
    if expected_revision is not null then raise exception 'Draft has changed' using errcode='40001'; end if;
    if target_plan_id is not null then
      select p.updated_at into base_time from public.weekly_plans p
      where p.id = target_plan_id and p.counselor_id = me and p.student_id = target_student_id and p.week_start = target_week_start;
      if not found then raise exception 'Plan not available' using errcode='42501'; end if;
    elsif exists (select 1 from public.weekly_plans p where p.counselor_id = me and p.student_id = target_student_id and p.week_start = target_week_start) then
      raise exception 'Open the existing plan' using errcode='40001';
    end if;
    insert into private.planner_working_drafts(counselor_id,student_id,week_start,plan_id,base_plan_updated_at,snapshot)
    values(me,target_student_id,target_week_start,target_plan_id,base_time,target_snapshot) returning * into current_draft;
  end if;
  return jsonb_build_object('revision',current_draft.revision::text,'updated_at',current_draft.updated_at,
    'base_plan_updated_at',current_draft.base_plan_updated_at);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_save_working_draft_checked(target_student_id uuid, target_week_start date, target_plan_id uuid, target_snapshot jsonb, expected_revision text, expected_base_plan_updated_at timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actual timestamptz;
begin
 perform private.require_planner_draft_access(target_student_id);
 if target_week_start is null then raise exception 'Invalid date' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text || ':' || target_student_id::text || ':' || target_week_start::text,73418));
 if expected_revision is null and target_plan_id is not null then
  if expected_base_plan_updated_at is null then raise exception 'Missing plan version' using errcode='40001'; end if;
  select p.updated_at into actual from public.weekly_plans p
   where p.id=target_plan_id and p.counselor_id=(select auth.uid()) and p.student_id=target_student_id and p.week_start=target_week_start for share;
  if not found or actual is distinct from expected_base_plan_updated_at then raise exception 'Published plan has changed' using errcode='40001'; end if;
 elsif target_plan_id is null and expected_base_plan_updated_at is not null then
  raise exception 'Invalid plan version' using errcode='22023';
 end if;
 -- Existing revisions retain their original base even if the live plan changes;
 -- counselors can still save work and resolve the conflict before publication.
 return public.planner_save_working_draft(target_student_id,target_week_start,target_plan_id,target_snapshot,expected_revision);
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_set_historical_review_completed(target_archive_id uuid, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid());
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then raise exception 'Only students can update review progress' using errcode='42501'; end if;
 if target_archive_id is null or target_completed is null then raise exception 'Invalid review' using errcode='22023'; end if;
 perform private.require_planner_review_access(me);
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text,73033));
 perform private.require_planner_review_access(me);
 update private.planner_review_history set completed=target_completed where id=target_archive_id and student_id=me;
 if not found then raise exception 'Review not available' using errcode='42501'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_set_review_completed(target_item_id uuid, target_offset integer, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid());
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then
  raise exception 'Only students can update review progress' using errcode='42501'; end if;
 if target_item_id is null or target_completed is null or target_offset is null or target_offset not in (1,3,7) then
  raise exception 'Invalid review' using errcode='22023'; end if;
 perform private.require_planner_review_access(me);
 -- Shared with progress and plan publication; makes validation and update atomic.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text,73033));
 perform private.require_planner_review_access(me);
 perform 1 from public.weekly_plan_items i join public.weekly_plans p on p.id=i.plan_id
 where i.id=target_item_id and p.student_id=me and p.status='published'::public.content_status
   and i.activity_type::text not in ('exam','simulation_exam','external_simulation_exam','makeup');
 if not found then raise exception 'Review not available' using errcode='42501'; end if;
 if target_completed then
  insert into private.planner_review_completions(item_id,review_offset) values(target_item_id,target_offset)
  on conflict(item_id,review_offset) do nothing;
 else
  delete from private.planner_review_completions where item_id=target_item_id and review_offset=target_offset;
 end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_set_review_today_v2(target_item_id uuid, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid());
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then raise exception 'Only students' using errcode='42501'; end if;
 if target_item_id is null or target_completed is null then raise exception 'Invalid review' using errcode='22023'; end if;
 perform private.require_planner_review_access(me);
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text,73033));
 perform private.require_planner_review_access(me);
 if not exists(select 1 from jsonb_array_elements(public.planner_review_today_v2(me)) r where r->>'item_id'=target_item_id::text) then
  raise exception 'Review not available today' using errcode='42501';
 end if;
 if target_completed then
  insert into private.planner_review_v2_completions(item_id,student_id) values(target_item_id,me)
  on conflict(item_id) do nothing;
 else
  delete from private.planner_review_v2_completions where item_id=target_item_id and student_id=me;
 end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.planner_set_spaced_review_completed(target_review_id uuid, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid());r private.planner_spaced_reviews%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role or target_review_id is null or target_completed is null then raise exception 'Student only' using errcode='42501';end if;
 perform private.require_planner_review_access(me);
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text,73033));
 perform private.require_planner_review_access(me);
 select * into r from private.planner_spaced_reviews where id=target_review_id and student_id=me for update;
 if not found or r.cancelled_at is not null or r.due_date<>timezone('Asia/Tehran',now())::date then raise exception 'Review unavailable' using errcode='42501';end if;
 update private.planner_spaced_reviews set completed_at=case when target_completed then coalesce(completed_at,now()) else null end where id=r.id;
end;$function$;

CREATE OR REPLACE FUNCTION public.planner_spaced_reviews_week(target_student_id uuid, target_week_start date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 perform private.require_planner_review_access(target_student_id);
 if target_week_start is null then raise exception 'Invalid date' using errcode='22023';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'item_id',r.source_item_id,'due_date',r.due_date,
  'offset',r.review_offset,'subject',r.subject,'chapter',r.chapter,'topics',r.topics,'review',r.review,'completed',r.completed_at is not null)
  order by r.due_date,r.subject,r.id),'[]'::jsonb) into result
 from private.planner_spaced_reviews r where r.student_id=target_student_id and r.cancelled_at is null
  and r.due_date between target_week_start and target_week_start+6;
 return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.planner_topic_history(target_student_id uuid, target_before date, target_grade integer, target_track text, target_subject text, target_chapter text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;
begin
 perform private.require_planner_draft_access(target_student_id);
 if target_before is null or target_grade is null or target_grade not in (9,10,11,12)
  or target_track is null or target_track not in ('konkur','final_exam') or target_subject is null or length(target_subject)>100
  or target_chapter is null or length(target_chapter)>160 then raise exception 'Invalid topic history request' using errcode='22023'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('date',d.date,'order',d.sort_order,'topicIds',d.ids) order by d.date,d.sort_order,d.id),'[]'::jsonb) into result from (
  select i.id,p.week_start+i.day_of_week as date,i.sort_order,
   (select coalesce(jsonb_agg(t->>'bankId' order by ord),'[]'::jsonb) from jsonb_array_elements(case when jsonb_typeof(e.data->'topics')='array' then e.data->'topics' else '[]'::jsonb end) with ordinality as a(t,ord)
    where jsonb_typeof(t)='object' and jsonb_typeof(t->'bankId')='string' and t->>'bankId'<>'') as ids
  from public.weekly_plans p join public.weekly_plan_items i on i.plan_id=p.id
  join private.planner_item_extras e on e.item_id=i.id
  where p.student_id=target_student_id and p.status='published'::public.content_status and p.week_start+i.day_of_week<target_before
   and i.source_grade=target_grade and i.preparation_track=target_track and i.subject=target_subject and coalesce(i.chapter,'')=target_chapter
   and jsonb_typeof(e.data->'topics')='array'
   and exists (select 1 from jsonb_array_elements(case when jsonb_typeof(e.data->'topics')='array' then e.data->'topics' else '[]'::jsonb end) t
    where jsonb_typeof(t)='object' and jsonb_typeof(t->'bankId')='string' and t->>'bankId'<>'')
  order by p.week_start+i.day_of_week desc,i.sort_order desc,i.id desc limit 100
 ) d where jsonb_array_length(d.ids)>0;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.prepare_phone_recovery(target_phone text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform private.attach_profile_phone_for_recovery(target_phone);
end;
$function$;

CREATE OR REPLACE FUNCTION public.published_article_author(target_resource_id uuid)
 RETURNS TABLE(full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p.full_name
  from public.resources r
  join public.profiles p on p.id = r.author_id
  where r.id = target_resource_id and r.status = 'published';
$function$;

CREATE OR REPLACE FUNCTION public.quote_student_renewal(target_grade smallint, target_field text, target_course text, target_months smallint, target_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); monthly bigint; renewal_monthly bigint; original bigint; final bigint; discount smallint:=0; attempt private.renewal_discount_attempts%rowtype; qid uuid; secret private.renewal_discount_secret%rowtype;
begin
 perform private.require_renewal_access();
 if target_grade is null or target_grade not between 9 and 12 or target_course is null or target_course not in ('base','progress') or target_months is null or target_months not in (1,3,6,12)
 or (target_grade=9 and target_field is not null) or (target_grade<>9 and (target_field is null or target_field not in ('mathematics','experimental_sciences','humanities')))
 or length(coalesce(target_code,''))>64 then raise exception 'Invalid selection' using errcode='22023'; end if;
 if not (select public.course_enrollment_open()) then raise exception 'Course capacity full' using errcode='P0001';end if;
 select monthly_price,renewal_discount_price into monthly,renewal_monthly from private.course_offer_settings where grade=target_grade and plan=target_course;
 if monthly is null then raise exception 'Offer unavailable' using errcode='22023';end if;
 if btrim(coalesce(target_code,''))<>'' then
   insert into private.renewal_discount_attempts(student_id) values(me) on conflict(student_id) do nothing;
   select * into attempt from private.renewal_discount_attempts where student_id=me for update;
   if attempt.window_start < now()-interval '15 minutes' then update private.renewal_discount_attempts set attempts=0,window_start=now() where student_id=me returning * into attempt;end if;
   if attempt.attempts>=8 then return jsonb_build_object('status','limited');end if;
   update private.renewal_discount_attempts set attempts=attempts+1 where student_id=me;
   select * into secret from private.renewal_discount_secret where singleton;
   if not found or pg_catalog.sha256(secret.salt||pg_catalog.convert_to(pg_catalog.upper(pg_catalog.btrim(target_code)),'UTF8')) is distinct from secret.digest then
    return jsonb_build_object('status','invalid');
   end if;
   discount:=15;
 end if;
 original:=monthly*target_months;
 if discount=15 and renewal_monthly is not null then final:=renewal_monthly*target_months; else final:=(original*(100-discount)+50)/100; end if;
 insert into private.renewal_quotes(student_id,grade,study_field,course_type,months,base_price,discount_percent,payable_price)
 values(me,target_grade,target_field,target_course,target_months,original,discount,final) returning id into qid;
 return jsonb_build_object('status','ok','quote_id',qid,'base_price',original,'discount_percent',discount,'payable_price',final);
end;$function$;

CREATE OR REPLACE FUNCTION public.record_sms_test_outcome(event_id text, outcome text, provider_code integer, elapsed_ms integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if outcome not in ('accepted','http_error','provider_rejected','unrecognized_response','timeout','network_error') or elapsed_ms is null or elapsed_ms<0 or elapsed_ms>60000 or (provider_code is not null and (provider_code < -999 or provider_code>599)) then raise exception 'Invalid diagnostic';end if; update private.sms_test_attempts t set outcome=record_sms_test_outcome.outcome,provider_code=record_sms_test_outcome.provider_code,elapsed_ms=record_sms_test_outcome.elapsed_ms where t.event_id=record_sms_test_outcome.event_id and t.outcome='reserved'; update private.sms_signup_attempts t set outcome=record_sms_test_outcome.outcome,provider_code=record_sms_test_outcome.provider_code,elapsed_ms=record_sms_test_outcome.elapsed_ms where t.event_id=record_sms_test_outcome.event_id and t.outcome='reserved';end;$function$;

CREATE OR REPLACE FUNCTION public.registration_directory()
 RETURNS TABLE(student_id uuid, full_name text, phone text, telegram_id text, grade smallint, study_field study_field, province text, city text, registration_status text, receipt_path text, receipt_name text, counselor_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 return query select p.id,p.full_name,coalesce(r.phone,p.phone),r.telegram_id,p.grade,p.study_field,r.province,r.city,p.registration_status,r.receipt_path,r.receipt_name,(select string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students a join public.profiles c on c.id=a.counselor_id where a.student_id=p.id and ((select private.current_user_role())='admin' or a.counselor_id=(select auth.uid()))),p.created_at from public.profiles p left join public.student_registrations r on r.student_id=p.id where p.role='student' and ((select private.current_user_role())='admin' or exists(select 1 from public.counselor_students a where a.student_id=p.id and a.counselor_id=(select auth.uid()))) order by p.created_at desc,p.id;
end;$function$;

CREATE OR REPLACE FUNCTION public.reject_blocked_request()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin if (select private.is_own_student_account_blocked()) then raise exception 'Account access is suspended' using errcode='42501';end if;end;$function$;

CREATE OR REPLACE FUNCTION public.review_content_submission(target_submission_id uuid, decision text, reason text, expected_version integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.content_submissions; p jsonb; table_name text; fields text[]; cols text; updates text; affected integer;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501'; end if;
 select * into s from public.content_submissions where id=target_submission_id for update;
 if not found or s.state<>'pending' or expected_version is null or s.version<>expected_version then raise exception 'Submission changed; reload'; end if;
 if decision is null or decision not in ('approve','reject') then raise exception 'Invalid decision'; end if;
 if decision='reject' and coalesce(char_length(btrim(reason)),0) not between 5 and 2000 then raise exception 'Rejection reason required (5-2000 characters)'; end if;
 if decision='approve' then
  p:=private.editorial_payload(s.kind,s.payload);
  if s.kind='podcasts' and p->>'audio_url' is null then raise exception 'Audio required'; end if;
  table_name:=case s.kind when 'resources' then 'resources' when 'news' then 'konkur_news' when 'podcasts' then 'podcasts' end;
  fields:=array['id','author_id','title','summary','body','status','published_at'];
  if s.kind in ('resources','podcasts') then fields:=fields||array['resource_type','grade','subject']; end if;
  if s.kind='news' then fields:=fields||array['source_name','source_url','source_published_at']; end if;
  if s.kind='podcasts' then fields:=fields||array['audio_url','audio_seconds']; end if;
  p:=p||jsonb_build_object('id',s.content_id,'author_id',s.author_id,'status','published','published_at',now());
  select string_agg(format('%I',f),','),string_agg(format('%I=excluded.%I',f,f),',') filter(where f not in ('id','author_id','published_at')) into cols,updates from unnest(fields) f;
  -- Conflict ownership is checked atomically, including NULL-author seed items.
  -- Revising a published item must retain its original publication date.
  execute format('insert into public.%I as live (%s) select %s from jsonb_populate_record(null::public.%I,$1) on conflict(id) do update set %s,published_at=coalesce(live.published_at,excluded.published_at) where live.author_id=excluded.author_id',table_name,cols,cols,table_name,updates) using p;
  get diagnostics affected=row_count;
  if affected<>1 then raise exception 'Content ownership changed' using errcode='42501'; end if;
 end if;
 update public.content_submissions set state=case when decision='approve' then 'published' else 'rejected' end,rejection_reason=case when decision='reject' then btrim(reason) else null end,reviewer_id=auth.uid(),reviewed_at=now(),updated_at=now(),version=version+1 where id=s.id;
 insert into private.content_review_events(submission_id,version,reviewer_id,decision,reason,payload) values(s.id,s.version,auth.uid(),decision,case when decision='reject' then btrim(reason) else null end,s.payload);
 return s.content_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_booklet_exam_with_window(target_exam_id uuid, target_title text, target_description text, target_audience exam_audience, target_starts_at timestamp with time zone, target_status content_status, target_booklets jsonb, target_exam_field text DEFAULT NULL::text, target_start_window_ends_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid;
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
 or not exists(select 1 from public.counselor_profiles where user_id=(select auth.uid()) and approval_status='approved')
 then raise exception 'Only approved counselors can manage exams' using errcode='42501'; end if;
 if target_start_window_ends_at is not null and
 (target_starts_at is null or target_start_window_ends_at<=target_starts_at
 or (target_start_window_ends_at at time zone 'Asia/Tehran')::date<>(target_starts_at at time zone 'Asia/Tehran')::date)
 then raise exception 'Invalid floating start window'; end if;
 if target_exam_id is not null then
 if exists(select 1 from public.exam_sessions where exam_id=target_exam_id) then
 raise exception 'An exam with started sessions cannot be edited'; end if;
 -- Clear a previous window before changing dates; any subsequent error rolls this back.
 update public.exams set start_window_ends_at=null where id=target_exam_id and counselor_id=(select auth.uid());
 end if;
 saved:=public.save_exam(target_exam_id,target_title,target_description,target_audience,
 target_starts_at,target_status,target_booklets,target_exam_field);
 update public.exams set start_window_ends_at=target_start_window_ends_at where id=saved;
 return saved;
end $function$;

CREATE OR REPLACE FUNCTION public.save_content_submission(target_kind text, target_content_id uuid, content_payload jsonb, send_for_review boolean, expected_version integer DEFAULT 0)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.content_submissions; cid uuid:=coalesce(target_content_id,gen_random_uuid()); owner_id uuid; existing_live boolean; clean jsonb; table_name text;
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role or not private.is_approved_counselor() then raise exception 'Approved counselor required' using errcode='42501'; end if;
 clean:=private.editorial_payload(target_kind,content_payload);
 if target_kind='podcasts' and send_for_review and clean->>'audio_url' is null then raise exception 'Audio required'; end if;
 table_name:=case target_kind when 'resources' then 'resources' when 'news' then 'konkur_news' when 'podcasts' then 'podcasts' end;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_kind||cid::text,0));
 execute format('select author_id,true from public.%I where id=$1',table_name) into owner_id,existing_live using cid;
 if existing_live and owner_id is distinct from auth.uid() then raise exception 'Not your content' using errcode='42501'; end if;
 select * into s from public.content_submissions where kind=target_kind and content_id=cid for update;
 if found then
  if s.author_id<>auth.uid() then raise exception 'Not your submission' using errcode='42501'; end if;
  if s.state='pending' or expected_version is null or s.version<>expected_version then raise exception 'Submission is under review or changed; reload'; end if;
  update public.content_submissions set payload=clean,state=case when send_for_review then 'pending' else 'draft' end,version=version+1,rejection_reason=null,reviewer_id=null,reviewed_at=null,submitted_at=case when send_for_review then now() else null end,updated_at=now() where id=s.id;
 else
  if expected_version is null or expected_version<>0 then raise exception 'Submission changed; reload'; end if;
  insert into public.content_submissions(kind,content_id,author_id,payload,state,submitted_at) values(target_kind,cid,auth.uid(),clean,case when send_for_review then 'pending' else 'draft' end,case when send_for_review then now() else null end);
 end if;
 return cid;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_designer_archive(target_exam_id uuid, target_title text, target_description text, target_booklets jsonb, target_exam_field text, target_subject text, target_chapter text, target_level text, target_topics text[], target_note text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid; topics text[]; level text := nullif(btrim(coalesce(target_level,'')),''); note text := nullif(btrim(coalesce(target_note,'')),'');
begin
 if level is not null and level not in ('آسان','متوسط','سخت') then raise exception 'Invalid archive level'; end if;
 if note is not null and char_length(note) > 3000 then raise exception 'Invalid archive note'; end if;
 select coalesce(array_agg(t order by first_pos),'{}') into topics from (
   select btrim(x) t, min(pos) first_pos from unnest(coalesce(target_topics,'{}')) with ordinality as u(x,pos)
   where btrim(x) <> '' group by btrim(x)) s;
 if cardinality(topics) > 40 or exists(select 1 from unnest(topics) t where char_length(t) > 120) then
   raise exception 'Invalid archive topics'; end if;
 saved := public.save_designer_archive(target_exam_id, target_title, target_description, target_booklets,
   target_exam_field, target_subject, target_chapter);
 update public.exams set archive_level=level, archive_topics=topics, archive_note=note where id=saved;
 return saved;
end $function$;

CREATE OR REPLACE FUNCTION public.save_designer_archive(target_exam_id uuid, target_title text, target_description text, target_booklets jsonb, target_exam_field text, target_subject text, target_chapter text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid; booklet jsonb; q integer := 1; n integer; k jsonb; i integer; invalid_pdf boolean;
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can manage exams' using errcode='42501'; end if;
 if char_length(btrim(coalesce(target_subject,''))) not between 1 and 120
    or char_length(btrim(coalesce(target_chapter,''))) > 160 then
   raise exception 'Invalid archive subject'; end if;
 if jsonb_typeof(target_booklets) is distinct from 'array' or jsonb_array_length(target_booklets) < 1 then
   raise exception 'Invalid booklets'; end if;
 if target_exam_id is not null and not exists(select 1 from public.exams e where e.id=target_exam_id
    and e.counselor_id=(select auth.uid()) and e.status in ('draft','archived')) then
   raise exception 'Exam not found'; end if;
 -- Same completeness rules as publication: a PDF and a 1-4 key for every question.
 for booklet in select value from jsonb_array_elements(target_booklets) loop
   if btrim(coalesce(booklet->>'pdfUrl','')) not like 'https://%' then
     raise exception 'Published booklet requires a valid PDF file'; end if;
   n := coalesce((booklet->>'questionCount')::integer,0);
   if n not between 1 and 200 then raise exception 'Invalid question count for booklet'; end if;
   k := coalesce(booklet->'keyAnswers','{}'::jsonb);
   if jsonb_typeof(k) is distinct from 'object' then raise exception 'Published exam requires a complete answer key'; end if;
   for i in q..q+n-1 loop
     if jsonb_typeof(k->i::text) is distinct from 'number' or (k->>i::text) !~ '^[1-4]$' then
       raise exception 'Published exam requires a valid key for every question'; end if;
   end loop;
   q := q + n;
 end loop;
 select exists(select 1 from jsonb_array_elements(target_booklets) b
   where nullif(btrim(coalesce(b->>'explanationPdfUrl','')),'') is not null
     and (length(btrim(b->>'explanationPdfUrl')) > 2048 or left(btrim(b->>'explanationPdfUrl'),8) <> 'https://'))
 into invalid_pdf;
 if invalid_pdf then raise exception 'Invalid explanation PDF'; end if;
 -- Reuse the canonical save as a draft (template/duration checks), then archive it.
 update public.exams set status='draft' where id=target_exam_id;
 saved := private.save_designer_exam_with_window(target_exam_id, target_title, target_description, 'own_students',
   now() + interval '1 day', 'draft', target_booklets, target_exam_field, null);
 update public.exam_booklets b set explanation_pdf_url=nullif(btrim(x.value->>'explanationPdfUrl'),'')
 from jsonb_array_elements(target_booklets) with ordinality as x(value,position)
 where b.exam_id=saved and b.sort_order=x.position-1;
 update public.weekly_plan_items set linked_exam_id=null where linked_exam_id=saved;
 delete from public.exam_students where exam_id=saved;
 update public.exams set status='archived', explicit_students=true,
   template_version=case when target_exam_field is null then null else 'national-1404-v1' end,
   archive_subject=btrim(target_subject), archive_chapter=nullif(btrim(coalesce(target_chapter,'')),'')
 where id=saved;
 return saved;
end $function$;

CREATE OR REPLACE FUNCTION public.save_designer_exam(target_exam_id uuid, target_title text, target_description text, target_student_ids uuid[], target_starts_at timestamp with time zone, target_status content_status, target_booklets jsonb, target_exam_field text DEFAULT NULL::text, target_start_window_ends_at timestamp with time zone DEFAULT NULL::timestamp with time zone, target_box_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid; invalid_pdf boolean;
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can manage exams' using errcode='42501';end if;
 if target_student_ids is null or cardinality(target_student_ids)>10000 then
   raise exception 'Invalid selected students';end if;
 if target_box_ids is null or cardinality(target_box_ids)>200 then
   raise exception 'Invalid exam boxes';end if;
 if (target_status='published' and cardinality(target_student_ids)=0 and cardinality(target_box_ids)=0)
    or exists(select 1 from unnest(target_student_ids) x(id) where not exists(
     select 1 from public.profiles p
     join public.counselor_students cs on cs.student_id=p.id
     join public.profiles c on c.id=cs.counselor_id and c.role='counselor'
     where p.id=x.id and p.role='student'))
 then raise exception 'Invalid selected students';end if;
 -- A new box must be a published, current/future 'exam' plan item of an active
 -- student, and must not already belong to another designer's exam. Boxes that
 -- are already attached to this exam stay valid even after their week passes.
 if exists(select 1 from unnest(target_box_ids) b(id) where not exists(
   select 1 from public.weekly_plan_items i
   join public.weekly_plans p on p.id=i.plan_id
   join public.profiles pr on pr.id=p.student_id
   where i.id=b.id and i.activity_type::text='exam' and p.status='published'
     and (
       (target_exam_id is not null and i.linked_exam_id=target_exam_id)
       or (
         (p.week_start + i.day_of_week) >= timezone('Asia/Tehran',now())::date
         and pr.role='student' and pr.registration_status='active'
         and (i.linked_exam_id is null
           or exists(select 1 from public.exams e where e.id=i.linked_exam_id and e.counselor_id=(select auth.uid())))
       )
     )
 )) then raise exception 'Invalid exam boxes';end if;
 if target_exam_id is not null then
   perform 1 from public.exams where id=target_exam_id and counselor_id=(select auth.uid()) for update;
   if not found then raise exception 'Exam not found';end if;
 end if;
 -- Lock both selected boxes and previously linked boxes to serialize designer
 -- edits with plan publication. NOWAIT avoids a cycle with a plan save that
 -- already holds box rows and is waiting on the exam row. A retry is safe.
 begin
   perform 1 from public.weekly_plan_items i
   where i.id=any(target_box_ids) or (target_exam_id is not null and i.linked_exam_id=target_exam_id)
   order by i.id for update nowait;
 exception when lock_not_available then
   raise exception 'Exam boxes are being updated; try again' using errcode='40001';
 end;
 -- The initial eligibility check happened before the locks: a box could have
 -- been deleted, moved or assigned in the meantime. Check again under lock.
 if exists(select 1 from unnest(target_box_ids) b(id) where not exists(
   select 1 from public.weekly_plan_items i
   join public.weekly_plans p on p.id=i.plan_id
   join public.profiles pr on pr.id=p.student_id
   where i.id=b.id and i.activity_type::text='exam' and p.status='published'
     and (
       (target_exam_id is not null and i.linked_exam_id=target_exam_id)
       or (
         (p.week_start + i.day_of_week) >= timezone('Asia/Tehran',now())::date
         and pr.role='student' and pr.registration_status='active'
         and (i.linked_exam_id is null
           or exists(select 1 from public.exams e where e.id=i.linked_exam_id and e.counselor_id=(select auth.uid())))
       )
     )
 )) then raise exception 'Invalid exam boxes';end if;
 -- The optional explanation belongs to the corresponding booklet, never to a student upload.
 if jsonb_typeof(target_booklets) is distinct from 'array' then raise exception 'Invalid booklets'; end if;
 select exists(select 1 from jsonb_array_elements(target_booklets) b
   where b ? 'explanationPdfUrl' and b->>'explanationPdfUrl' is not null
     and trim(b->>'explanationPdfUrl') <> ''
     and (length(trim(b->>'explanationPdfUrl')) > 2048 or left(trim(b->>'explanationPdfUrl'),8) <> 'https://'))
 into invalid_pdf;
 if invalid_pdf then raise exception 'Invalid explanation PDF'; end if;
 saved:=private.save_designer_exam_with_window(target_exam_id,target_title,target_description,'own_students',target_starts_at,target_status,target_booklets,target_exam_field,target_start_window_ends_at);
 -- The canonical save rebuilds booklets. Attach each optional PDF in the same
 -- transaction so a failed save never leaves the answer sheet mismatched.
 update public.exam_booklets b set explanation_pdf_url=nullif(trim(x.value->>'explanationPdfUrl'),'')
 from jsonb_array_elements(target_booklets) with ordinality as x(value,position)
 where b.exam_id=saved and b.sort_order=x.position-1;
 update public.exams set explicit_students=true,template_version=case when target_exam_field is null then null else 'national-1404-v1' end where id=saved;
 update public.weekly_plan_items set linked_exam_id=null
   where linked_exam_id=saved and not (id=any(target_box_ids));
 update public.weekly_plan_items set linked_exam_id=saved
   where id=any(target_box_ids) and activity_type::text='exam';
 delete from public.exam_students where exam_id=saved;
 insert into public.exam_students(exam_id,student_id) select saved,id from (select distinct unnest(target_student_ids) id) selected;
 return saved;
end $function$;

CREATE OR REPLACE FUNCTION public.save_exam(target_exam_id uuid, target_title text, target_description text, target_audience exam_audience, target_starts_at timestamp with time zone, target_status content_status, target_booklets jsonb, target_exam_field text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  saved_exam_id uuid; booklet jsonb; booklet_idx integer := 0;
  total_duration integer := 0; current_start_q integer := 1;
  current_q_count integer; current_duration integer;
  booklet_title text; booklet_pdf text; booklet_keys jsonb; question_idx integer;
begin
  if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
   and not ((select private.current_user_role())='counselor' and exists(select 1 from public.counselor_profiles where user_id=(select auth.uid()) and approval_status='approved'))
  then raise exception 'Only exam designers or approved legacy counselors can manage exams' using errcode='42501'; end if;
  if target_exam_field is not null and (select private.current_user_role())='exam_designer' then
    if private.konkur_template(target_exam_field) is null or jsonb_array_length(target_booklets)<>jsonb_array_length(private.konkur_template(target_exam_field)) then raise exception 'Invalid exam template'; end if;
    for booklet_idx in 0..jsonb_array_length(target_booklets)-1 loop
      booklet:=target_booklets->booklet_idx;
      if booklet->>'title' is distinct from (private.konkur_template(target_exam_field)->booklet_idx)->>'title'
       or (booklet->>'questionCount')::integer is distinct from ((private.konkur_template(target_exam_field)->booklet_idx)->>'questionCount')::integer
       or (booklet->>'durationMinutes')::integer is distinct from ((private.konkur_template(target_exam_field)->booklet_idx)->>'durationMinutes')::integer
      then raise exception 'Invalid exam template';end if;
    end loop;
    booklet_idx:=0;
  end if;
  if char_length(trim(target_title)) not between 3 and 160
    or char_length(coalesce(target_description,'')) > 3000
    or target_status not in ('draft','published')
    or target_starts_at is null or target_starts_at <= now() + interval '1 minute'
    or (target_exam_field is not null and target_exam_field not in ('mathematics','experimental_sciences','humanities','arts','foreign_languages'))
  then raise exception 'Invalid exam metadata or schedule'; end if;
  if jsonb_typeof(target_booklets) <> 'array' or jsonb_array_length(target_booklets) < 1 then raise exception 'Exam must have at least one booklet'; end if;
  for booklet in select value from jsonb_array_elements(target_booklets) loop
    current_duration := coalesce((booklet->>'durationMinutes')::integer,0);
    if current_duration not between 1 and 360 then raise exception 'Invalid booklet duration'; end if;
    total_duration := total_duration + current_duration;
  end loop;
  if total_duration > 600 then raise exception 'Total exam duration exceeds maximum limit'; end if;
  if target_exam_id is null then
    insert into public.exams(counselor_id,title,description,mode,audience,starts_at,duration_minutes,status,exam_field)
    values((select auth.uid()),trim(target_title),nullif(trim(target_description),''),'booklet'::public.exam_mode,target_audience,target_starts_at,total_duration::smallint,target_status,target_exam_field)
    returning id into saved_exam_id;
  else
    if exists(select 1 from public.exam_attempts where exam_id=target_exam_id) then raise exception 'An exam with submissions cannot be edited'; end if;
    update public.exams set title=trim(target_title),description=nullif(trim(target_description),''),mode='booklet'::public.exam_mode,audience=target_audience,starts_at=target_starts_at,duration_minutes=total_duration::smallint,status=target_status,exam_field=target_exam_field
    where id=target_exam_id and counselor_id=(select auth.uid()) returning id into saved_exam_id;
    if saved_exam_id is null then raise exception 'Exam not found'; end if;
    delete from public.exam_booklets where exam_id=saved_exam_id;
  end if;
  for booklet in select value from jsonb_array_elements(target_booklets) loop
    booklet_title := trim(coalesce(booklet->>'title',''));
    if char_length(booklet_title) not between 1 and 160 then booklet_title := 'دفترچه ' || (booklet_idx+1); end if;
    booklet_pdf := trim(coalesce(booklet->>'pdfUrl',''));
    if target_status='published' and (booklet_pdf='' or booklet_pdf not like 'https://%') then raise exception 'Published booklet requires a valid PDF file'; end if;
    current_q_count := coalesce((booklet->>'questionCount')::integer,0);
    if current_q_count not between 1 and 200 then raise exception 'Invalid question count for booklet'; end if;
    current_duration := coalesce((booklet->>'durationMinutes')::integer,0);
    booklet_keys := coalesce(booklet->'keyAnswers','{}'::jsonb);
    if target_status='published' then
      if jsonb_typeof(booklet_keys) is distinct from 'object' then
        raise exception 'Published exam requires a complete answer key';
      end if;
      for question_idx in current_start_q..(current_start_q+current_q_count-1) loop
        if jsonb_typeof(booklet_keys->question_idx::text) is distinct from 'number'
           or (booklet_keys->>question_idx::text) !~ '^[1-4]$' then
          raise exception 'Published exam requires a valid key for every question';
        end if;
      end loop;
    end if;
    insert into public.exam_booklets(exam_id,title,pdf_url,question_count,start_question_number,end_question_number,duration_minutes,sort_order,key_answers,subject_ranges)
    values(saved_exam_id,booklet_title,booklet_pdf,current_q_count::smallint,current_start_q::smallint,(current_start_q+current_q_count-1)::smallint,current_duration::smallint,booklet_idx::smallint,booklet_keys,
      case when target_exam_field is not null and (select private.current_user_role())='exam_designer' then private.konkur_template(target_exam_field)->booklet_idx->'subjects'
      else jsonb_build_array(jsonb_build_object('id',booklet_title,'title',booklet_title,'start',current_start_q,'end',current_start_q+current_q_count-1)) end);
    current_start_q := current_start_q + current_q_count; booklet_idx := booklet_idx + 1;
  end loop;
  return saved_exam_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_exam(target_exam_id uuid, target_title text, target_description text, target_mode exam_mode, target_audience exam_audience, target_question_pdf_url text, target_status content_status, target_questions jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  saved_exam_id uuid;
  question jsonb;
  question_index integer := 0;
  option_value jsonb;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
    or not exists (
      select 1 from public.counselor_profiles cp
      where cp.user_id = (select auth.uid()) and cp.approval_status = 'approved'
    )
  then
    raise exception 'Only approved counselors can manage exams';
  end if;

  if char_length(trim(target_title)) not between 3 and 160
    or char_length(coalesce(target_description, '')) > 3000
    or target_status not in ('draft', 'published')
  then
    raise exception 'Invalid exam metadata';
  end if;

  if target_mode = 'pdf' then
    if target_question_pdf_url is null
      or target_question_pdf_url not like 'https://ik.imagekit.io/%'
      or coalesce(jsonb_array_length(target_questions), 0) <> 0
    then
      raise exception 'PDF exam requires a valid question file';
    end if;
  elsif target_mode = 'multiple_choice' then
    if target_question_pdf_url is not null
      or jsonb_typeof(target_questions) <> 'array'
      or jsonb_array_length(target_questions) not between 1 and 100
    then
      raise exception 'Multiple choice exam requires questions';
    end if;
  end if;

  if target_exam_id is null then
    insert into public.exams (
      counselor_id, title, description, mode, audience, question_pdf_url, status
    ) values (
      (select auth.uid()), trim(target_title), nullif(trim(target_description), ''),
      target_mode, target_audience, target_question_pdf_url, target_status
    ) returning id into saved_exam_id;
  else
    if exists (
      select 1 from public.exam_attempts attempt where attempt.exam_id = target_exam_id
    ) then
      raise exception 'An exam with submissions cannot be edited';
    end if;
    update public.exams
    set title = trim(target_title),
        description = nullif(trim(target_description), ''),
        mode = target_mode,
        audience = target_audience,
        question_pdf_url = target_question_pdf_url,
        status = target_status
    where id = target_exam_id and counselor_id = (select auth.uid())
    returning id into saved_exam_id;
    if saved_exam_id is null then raise exception 'Exam not found'; end if;
    delete from public.exam_questions where exam_id = saved_exam_id;
  end if;

  if target_mode = 'multiple_choice' then
    for question in select value from jsonb_array_elements(target_questions)
    loop
      if char_length(trim(question->>'prompt')) not between 1 and 1000
        or jsonb_typeof(question->'options') <> 'array'
        or jsonb_array_length(question->'options') not between 2 and 6
        or (question->>'correctOption')::integer < 0
        or (question->>'correctOption')::integer >= jsonb_array_length(question->'options')
      then
        raise exception 'Invalid exam question';
      end if;
      for option_value in select value from jsonb_array_elements(question->'options')
      loop
        if char_length(trim(option_value #>> '{}')) not between 1 and 500 then
          raise exception 'Invalid exam option';
        end if;
      end loop;
      insert into public.exam_questions (
        exam_id, prompt, options, correct_option, sort_order
      ) values (
        saved_exam_id,
        trim(question->>'prompt'),
        question->'options',
        (question->>'correctOption')::smallint,
        question_index
      );
      question_index := question_index + 1;
    end loop;
  end if;

  return saved_exam_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.save_student_account_details(payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); name_value text;
begin
 if not exists(select 1 from public.profiles p join auth.users u on u.id=p.id
               where p.id=me and p.role='student' and (u.email_confirmed_at is not null or u.phone_confirmed_at is not null))
 then raise exception 'Confirmed student required'; end if;
 perform 1 from public.profiles where id=me for update;
 name_value:=nullif(regexp_replace(btrim(coalesce(payload->>'full_name','')),'\s+',' ','g'),'');
 if name_value is null or char_length(name_value) not between 3 and 121 or position(' ' in name_value)=0
 then raise exception 'Complete full name required'; end if;
 if nullif(payload->>'grade','') is null or nullif(payload->>'grade','')::smallint not in (9,10,11,12)
    or (nullif(payload->>'grade','')::smallint=9 and nullif(payload->>'study_field','') is not null)
    or (nullif(payload->>'grade','')::smallint<>9 and nullif(payload->>'study_field','') is null)
 then raise exception 'Valid grade and study field required'; end if;
 insert into public.student_account_details(student_id,full_name,phone,telegram_id,grade,study_field,province,city,additional_notes)
 values(me,name_value,nullif(payload->>'phone',''),nullif(payload->>'telegram_id',''),
        nullif(payload->>'grade','')::smallint,nullif(payload->>'study_field','')::public.study_field,
        btrim(payload->>'province'),btrim(payload->>'city'),coalesce(payload->>'additional_notes',''))
 on conflict(student_id) do update set full_name=excluded.full_name,phone=excluded.phone,telegram_id=excluded.telegram_id,
  grade=excluded.grade,study_field=excluded.study_field,province=excluded.province,city=excluded.city,
  additional_notes=excluded.additional_notes,updated_at=now();
 update public.profiles set full_name=name_value,phone=nullif(payload->>'phone',''),
  grade=nullif(payload->>'grade','')::smallint,study_field=nullif(payload->>'study_field','')::public.study_field
 where id=me;
 -- Deliberately do not change registration_status, counselor assignments or payment.
end;$function$;

CREATE OR REPLACE FUNCTION public.save_student_daily_note(target_day date, target_note text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid := (select auth.uid()); cleaned text := pg_catalog.btrim(target_note);
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role
    or not private.student_services_active(me) then
   raise exception 'Active student required';
 end if;
 if target_day is null or target_day < date '2020-01-01'
    or target_day > timezone('Asia/Tehran',now())::date then
   raise exception 'Only past and current days can be edited';
 end if;
 if cleaned is null or pg_catalog.char_length(cleaned)>2000 then
   raise exception 'Invalid daily note';
 end if;
 if cleaned='' then
   delete from public.student_daily_notes where student_id=me and day=target_day;
 else
   insert into public.student_daily_notes(student_id,day,note) values(me,target_day,cleaned)
   on conflict (student_id,day) do update set note=excluded.note,updated_at=now();
 end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan(target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  saved_plan_id uuid;
  item jsonb;
  item_index integer := 0;
  item_day smallint;
  item_duration smallint;
  item_activity public.study_activity_type;
  tehran_today date := timezone('Asia/Tehran', now())::date;
  current_week_start date;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Only counselors can save weekly plans';
  end if;

  if not exists (
    select 1 from public.counselor_students
    where counselor_id = (select auth.uid())
      and student_id = target_student_id
  ) then
    raise exception 'Select the student before creating a plan';
  end if;

  if target_week_start is null then
    raise exception 'Week start is required';
  end if;

  current_week_start := tehran_today - ((extract(dow from tehran_today)::integer + 1) % 7);

  if extract(dow from target_week_start)::integer <> 6
    or target_week_start < current_week_start
  then
    raise exception 'Week must start on an available Saturday';
  end if;

  if target_status not in ('draft'::public.content_status, 'published'::public.content_status) then
    raise exception 'Unsupported plan status';
  end if;

  if jsonb_typeof(target_items) <> 'array'
    or jsonb_array_length(target_items) = 0
    or jsonb_array_length(target_items) > 100
  then
    raise exception 'Plan must have between 1 and 100 items';
  end if;

  insert into public.weekly_plans (counselor_id, student_id, week_start, title, notes, status)
  values (
    (select auth.uid()), target_student_id, target_week_start,
    left(coalesce(nullif(btrim(target_title), ''), 'برنامه هفتگی'), 120),
    nullif(left(btrim(coalesce(target_notes, '')), 2000), ''), target_status
  )
  on conflict (counselor_id, student_id, week_start)
  do update set title = excluded.title, notes = excluded.notes, status = excluded.status
  returning id into saved_plan_id;

  delete from public.weekly_plan_items where plan_id = saved_plan_id;

  for item in select value from jsonb_array_elements(target_items)
  loop
    item_day := (item ->> 'dayOfWeek')::smallint;
    item_duration := (item ->> 'durationMinutes')::smallint;
    item_activity := (item ->> 'activityType')::public.study_activity_type;

    if item_day not between 0 and 6
      or target_week_start + item_day < tehran_today
      or item_duration not between 15 and 720
      or nullif(btrim(item ->> 'subject'), '') is null
    then
      raise exception 'Invalid or past plan item';
    end if;

    insert into public.weekly_plan_items (
      plan_id, day_of_week, start_time, duration_minutes, subject,
      chapter, activity_type, details, sort_order
    )
    values (
      saved_plan_id, item_day, null, item_duration,
      left(btrim(item ->> 'subject'), 100),
      nullif(left(btrim(coalesce(item ->> 'chapter', '')), 160), ''),
      item_activity,
      nullif(left(btrim(coalesce(item ->> 'details', '')), 500), ''),
      item_index
    );
    item_index := item_index + 1;
  end loop;

  return saved_plan_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v2(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  saved_plan_id uuid;
  existing_status public.content_status;
  item jsonb;
  item_index integer := 0;
  item_day smallint;
  item_duration smallint;
  item_activity public.study_activity_type;
  item_target_test_count smallint;
  item_date date;
  tehran_today date := timezone('Asia/Tehran', now())::date;
  current_week_start date;
  is_published_edit boolean := false;
begin
  if (select private.current_user_role())
    is distinct from 'counselor'::public.app_role
  then
    raise exception 'Only counselors can save weekly plans';
  end if;

  if not exists (
    select 1
    from public.counselor_students
    where counselor_id = (select auth.uid())
      and student_id = target_student_id
  ) then
    raise exception 'Select the student before creating a plan';
  end if;

  current_week_start :=
    tehran_today - ((extract(dow from tehran_today)::integer + 1) % 7);

  if target_week_start is null
    or extract(dow from target_week_start)::integer <> 6
    or target_week_start < current_week_start
  then
    raise exception 'Week must start on an available Saturday';
  end if;

  if target_status not in (
    'draft'::public.content_status,
    'published'::public.content_status
  ) then
    raise exception 'Unsupported plan status';
  end if;

  if jsonb_typeof(target_items) <> 'array'
    or jsonb_array_length(target_items) > 100
  then
    raise exception 'Plan must contain a valid item list';
  end if;

  select id, status
  into saved_plan_id, existing_status
  from public.weekly_plans
  where counselor_id = (select auth.uid())
    and student_id = target_student_id
    and week_start = target_week_start
  for update;

  if saved_plan_id is null then
    if target_plan_id is not null then
      raise exception 'The selected plan no longer exists';
    end if;

    if jsonb_array_length(target_items) = 0 then
      raise exception 'A new plan must contain at least one item';
    end if;

    insert into public.weekly_plans (
      counselor_id,
      student_id,
      week_start,
      title,
      notes,
      status
    )
    values (
      (select auth.uid()),
      target_student_id,
      target_week_start,
      left(coalesce(nullif(btrim(target_title), ''), 'برنامه هفتگی'), 120),
      nullif(left(btrim(coalesce(target_notes, '')), 2000), ''),
      target_status
    )
    returning id into saved_plan_id;
  else
    if target_plan_id is null or target_plan_id <> saved_plan_id then
      raise exception 'This week already has a plan; open it in edit mode';
    end if;

    is_published_edit :=
      existing_status = 'published'::public.content_status;

    if is_published_edit
      and target_status <> 'published'::public.content_status
    then
      raise exception 'A published plan cannot return to draft';
    end if;

    update public.weekly_plans
    set
      title = left(
        coalesce(nullif(btrim(target_title), ''), 'برنامه هفتگی'),
        120
      ),
      notes = nullif(
        left(btrim(coalesce(target_notes, '')), 2000),
        ''
      ),
      status = target_status
    where id = saved_plan_id;

    if is_published_edit then
      delete from public.weekly_plan_items
      where plan_id = saved_plan_id
        and target_week_start + day_of_week > tehran_today;
    else
      delete from public.weekly_plan_items
      where plan_id = saved_plan_id
        and target_week_start + day_of_week >= tehran_today;
    end if;
  end if;

  for item in select value from jsonb_array_elements(target_items)
  loop
    item_day := (item ->> 'dayOfWeek')::smallint;
    item_duration := (item ->> 'durationMinutes')::smallint;
    item_activity := (item ->> 'activityType')::public.study_activity_type;
    item_target_test_count := nullif(item ->> 'targetTestCount', '')::smallint;
    item_date := target_week_start + item_day;

    if item_day not between 0 and 6
      or item_duration not between 15 and 720
      or nullif(btrim(item ->> 'subject'), '') is null
      or (
        item_activity = 'practice_tests'::public.study_activity_type
        and (item_target_test_count is null or item_target_test_count not between 1 and 5000)
      )
      or (
        item_activity <> 'practice_tests'::public.study_activity_type
        and item_target_test_count is not null
      )
      or (
        is_published_edit
        and item_date <= tehran_today
      )
      or (
        not is_published_edit
        and item_date < tehran_today
      )
    then
      raise exception 'Invalid or locked plan item';
    end if;

    insert into public.weekly_plan_items (
      plan_id,
      day_of_week,
      start_time,
      duration_minutes,
      subject,
      chapter,
      activity_type,
      target_test_count,
      details,
      sort_order
    )
    values (
      saved_plan_id,
      item_day,
      null,
      item_duration,
      left(btrim(item ->> 'subject'), 100),
      nullif(left(btrim(coalesce(item ->> 'chapter', '')), 160), ''),
      item_activity,
      item_target_test_count,
      nullif(left(btrim(coalesce(item ->> 'details', '')), 500), ''),
      item_index
    );

    item_index := item_index + 1;
  end loop;

  if not exists (
    select 1
    from public.weekly_plan_items
    where plan_id = saved_plan_id
  ) then
    raise exception 'Plan must contain at least one item';
  end if;

  return saved_plan_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v3(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved_plan_id uuid; existing_status public.content_status; item jsonb; item_index integer:=0; item_day smallint; item_duration smallint; item_activity public.study_activity_type; item_target_test_count smallint; item_date date; item_id uuid; seen_ids uuid[]:=array[]::uuid[]; tehran_today date:=timezone('Asia/Tehran',now())::date; is_published_edit boolean:=false; edit_today boolean:=current_setting('nova.edit_published_today',true)='on'; edit_floor date:=case when current_setting('nova.edit_published_today',true)='on' then private.planner_edit_floor() else timezone('Asia/Tehran',now())::date end;
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Only counselors can save weekly plans'; end if;
 if not exists(select 1 from public.counselor_students where counselor_id=(select auth.uid()) and student_id=target_student_id) then raise exception 'Select the student before creating a plan'; end if;
 if target_week_start is null or (target_plan_id is null and target_week_start<edit_floor) or target_week_start+6<edit_floor then raise exception 'Choose today or a future date for a new seven-day plan'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 if target_status not in ('draft'::public.content_status,'published'::public.content_status) then raise exception 'Unsupported plan status'; end if;
 if jsonb_typeof(target_items)<>'array' or jsonb_array_length(target_items)>100 then raise exception 'Plan must contain a valid item list'; end if;
 select id,status into saved_plan_id,existing_status from public.weekly_plans where counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update;
 if saved_plan_id is null then
  if target_plan_id is not null then raise exception 'The selected plan no longer exists'; end if;
  if jsonb_array_length(target_items)=0 then raise exception 'A new plan must contain at least one item'; end if;
  insert into public.weekly_plans(counselor_id,student_id,week_start,title,notes,status)
  values((select auth.uid()),target_student_id,target_week_start,left(coalesce(nullif(btrim(target_title),''),'برنامه هفتگی'),120),nullif(left(btrim(coalesce(target_notes,'')),2000),''),target_status) returning id into saved_plan_id;
 else
  if target_plan_id is null or target_plan_id<>saved_plan_id then raise exception 'This week already has a plan; open it in edit mode'; end if;
  is_published_edit:=existing_status='published'::public.content_status;
  if is_published_edit and target_status<>'published'::public.content_status then raise exception 'A published plan cannot return to draft'; end if;
  update public.weekly_plans set title=left(coalesce(nullif(btrim(target_title),''),'برنامه هفتگی'),120),notes=nullif(left(btrim(coalesce(target_notes,'')),2000),''),status=target_status where id=saved_plan_id;
  if is_published_edit and edit_today then
   perform 1 from public.weekly_plan_items where plan_id=saved_plan_id and target_week_start+day_of_week between edit_floor and tehran_today for update;
   delete from public.weekly_plan_items where plan_id=saved_plan_id and target_week_start+day_of_week>tehran_today;
   if exists(select 1 from public.weekly_plan_items i where i.plan_id=saved_plan_id and target_week_start+i.day_of_week between edit_floor and tehran_today
      and not exists(select 1 from jsonb_array_elements(target_items) submitted where submitted.value->>'id'=i.id::text and (submitted.value->>'dayOfWeek')::smallint=i.day_of_week)
      and (i.linked_exam_id is not null or exists(select 1 from public.weekly_plan_item_completions c where c.item_id=i.id)))
   then raise exception 'Cannot remove a completed activity or linked exam box from today' using errcode='PZ001'; end if;
   delete from public.weekly_plan_items i where i.plan_id=saved_plan_id and target_week_start+i.day_of_week between edit_floor and tehran_today
     and not exists(select 1 from jsonb_array_elements(target_items) submitted where submitted.value->>'id'=i.id::text and (submitted.value->>'dayOfWeek')::smallint=i.day_of_week);
  elsif is_published_edit then
   delete from public.weekly_plan_items where plan_id=saved_plan_id and target_week_start+day_of_week>tehran_today;
  else
   delete from public.weekly_plan_items where plan_id=saved_plan_id and target_week_start+day_of_week>=edit_floor;
  end if;
 end if;
 for item in select value from jsonb_array_elements(target_items) loop
  item_day:=(item->>'dayOfWeek')::smallint; item_duration:=(item->>'durationMinutes')::smallint; item_activity:=(item->>'activityType')::public.study_activity_type;
  item_target_test_count:=nullif(item->>'targetTestCount','')::smallint; item_date:=target_week_start+item_day;
  if item_day not between 0 and 6 or item_duration not between 15 and 720 or nullif(btrim(item->>'subject'),'') is null
    or (item_activity='practice_tests'::public.study_activity_type and (item_target_test_count is null or item_target_test_count not between 1 and 5000))
    or (item_activity<>'practice_tests'::public.study_activity_type and item_target_test_count is not null)
    or (is_published_edit and (item_date<edit_floor or (not edit_today and item_date=tehran_today)))
    or (not is_published_edit and item_date<edit_floor) then raise exception 'Invalid or locked plan item'; end if;
  item_id:=nullif(item->>'id','')::uuid;
  if item_id is not null then
   if not is_published_edit or not edit_today or item_date not between edit_floor and tehran_today or item_id=any(seen_ids) then raise exception 'Invalid or duplicate plan item id'; end if;
   seen_ids:=array_append(seen_ids,item_id);
   update public.weekly_plan_items i set duration_minutes=item_duration,subject=left(btrim(item->>'subject'),100),
     chapter=nullif(left(btrim(coalesce(item->>'chapter','')),160),''),activity_type=item_activity,target_test_count=item_target_test_count,
     details=nullif(left(btrim(coalesce(item->>'details','')),500),''),sort_order=item_index
   where i.id=item_id and i.plan_id=saved_plan_id and i.day_of_week=item_day
     and (i.linked_exam_id is null or (item_activity='exam'::public.study_activity_type and i.subject=left(btrim(item->>'subject'),100)
       and coalesce(i.chapter,'')=left(btrim(coalesce(item->>'chapter','')),160)))
     and (i.activity_type=item_activity or not exists(select 1 from public.weekly_plan_item_completions c where c.item_id=i.id));
   if not found then raise exception 'Today activity has changed or is protected' using errcode='PZ001'; end if;
  else
   insert into public.weekly_plan_items(plan_id,day_of_week,start_time,duration_minutes,subject,chapter,activity_type,target_test_count,details,sort_order)
   values(saved_plan_id,item_day,null,item_duration,left(btrim(item->>'subject'),100),nullif(left(btrim(coalesce(item->>'chapter','')),160),''),item_activity,
     item_target_test_count,nullif(left(btrim(coalesce(item->>'details','')),500),''),item_index);
  end if;
  item_index:=item_index+1;
 end loop;
 if not exists(select 1 from public.weekly_plan_items where plan_id=saved_plan_id) then raise exception 'Plan must contain at least one item'; end if;
 return saved_plan_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v4(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid; item jsonb; item_index integer:=0; g smallint; track text; y smallint; student_grade smallint; student_field text; original_status public.content_status; today date:=timezone('Asia/Tehran',now())::date;
begin
 if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then raise exception 'Only counselors can save plans'; end if;
 if not exists(select 1 from public.counselor_students where student_id=target_student_id and counselor_id=(select auth.uid())) then raise exception 'Student not assigned'; end if;
 if target_items is null or jsonb_typeof(target_items)<>'array' or jsonb_array_length(target_items)>100 then raise exception 'Invalid items'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033));
 select grade,study_field::text into student_grade,student_field from public.profiles where id=target_student_id;
 if target_plan_id is not null then select status into original_status from public.weekly_plans where id=target_plan_id and counselor_id=(select auth.uid()) for update; end if;
 for item in select value from jsonb_array_elements(target_items) loop
  g:=nullif(item->>'sourceGrade','')::smallint;track:=coalesce(item->>'preparationTrack','konkur');y:=nullif(item->>'examYear','')::smallint;
  if track not in ('konkur','final_exam') or (g is not null and (g not in (9,10,11,12))) then raise exception 'Invalid curriculum grade or track'; end if;
  if track='konkur' and (y is not null or (g=9 and (btrim(item->>'subject')<>'هوش و استعداد تحلیلی' or nullif(btrim(item->>'recommendedPublisher'),'') is not null))) then raise exception 'Invalid grade nine aptitude subject or exam year'; end if;
  if track='final_exam' then
   if g is null or not exists(select 1 from public.school_subjects official where (g=9 or official.study_field::text=student_field) and official.grade=g and official.subject=btrim(item->>'subject')) then raise exception 'Subject not in school curriculum'; end if;
  end if;
 end loop;
 -- Delegate all existing authorization, date locks, overlap checks and atomic persistence to v3.
 saved:=public.save_weekly_plan_v3(target_plan_id,target_student_id,target_week_start,target_title,target_notes,target_status,target_items);
 for item in select value from jsonb_array_elements(target_items) loop
  update public.weekly_plan_items set source_grade=nullif(item->>'sourceGrade','')::smallint,preparation_track=coalesce(item->>'preparationTrack','konkur'),exam_year=null
  where plan_id=saved and sort_order=item_index and day_of_week=(item->>'dayOfWeek')::smallint
   and ((original_status='published'::public.content_status and (target_week_start+day_of_week>today or (current_setting('nova.edit_published_today',true)='on' and target_week_start+day_of_week between private.planner_edit_floor() and today))) or (original_status is distinct from 'published'::public.content_status and target_week_start+day_of_week>=case when current_setting('nova.edit_published_today',true)='on' then private.planner_edit_floor() else today end));
  item_index:=item_index+1;
 end loop;
 return saved;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v5(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb, target_routines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  saved uuid;
  original_routines jsonb;
  original_status public.content_status;
  normalized jsonb;
  saved_links jsonb := '[]'::jsonb;
  link jsonb;
  candidate_id uuid;
  candidate_count integer;
  mapping_count integer;
  has_source_ids boolean := false;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Only counselors can save plans';
  end if;
  if not exists (
    select 1 from public.counselor_students
    where student_id = target_student_id and counselor_id = (select auth.uid())
  ) then
    raise exception 'Student not assigned';
  end if;

  normalized := public.normalize_weekly_plan_routines(target_routines);

  if target_plan_id is not null then
    select routines, status into original_routines, original_status
    from public.weekly_plans
    where id = target_plan_id and counselor_id = (select auth.uid())
    for update;
    -- The legacy direct v5 caller has not acquired the student lock yet.
    -- Never wait for it while holding the plan row: older writers acquire the
    -- same locks in the reverse order. A conflict rolls back and can be retried.
    if found then
      if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)) then
        raise exception 'Student plan is busy; retry saving' using errcode='40001';
      end if;
      -- Hold each item before taking the link snapshot, so an exam assignment
      -- cannot slip in after the snapshot and be lost during item replacement.
      perform 1 from public.weekly_plan_items i where i.plan_id=target_plan_id
      order by i.id for update;
    end if;
    select coalesce(jsonb_agg(jsonb_build_object(
      'id',i.id,'day',i.day_of_week,'subject',i.subject,
      'chapter',coalesce(i.chapter,''),'exam',i.linked_exam_id
    )),'[]'::jsonb) into saved_links
    from public.weekly_plan_items i
    where i.plan_id=target_plan_id and i.activity_type::text='exam' and i.linked_exam_id is not null;
  end if;

  -- A source-aware client must refer only to distinct items from this exact
  -- plan. Stale IDs are conflicts, never evidence that a link was removed.
  select exists(select 1 from jsonb_array_elements(target_items) x where x ? 'sourceItemId') into has_source_ids;
  if has_source_ids and (
    exists(select 1 from jsonb_array_elements(target_items) x where x->>'sourceItemId' is not null
      and not exists(select 1 from public.weekly_plan_items i where i.plan_id=target_plan_id and i.id::text=x->>'sourceItemId'))
    or exists(select 1 from jsonb_array_elements(target_items) x where x->>'sourceItemId' is not null
      group by x->>'sourceItemId' having count(*)>1)
  ) then raise exception 'Invalid or duplicate source identity' using errcode='PZ002'; end if;

  -- A cached older planner sends only the original routine fields. Retain
  -- second-routine values already stored for that day unless explicitly sent.
  if original_routines is not null then
    select jsonb_agg(
      item.value
      || case when not (item.value ? 'secondSubject') and previous.value ? 'secondSubject'
           then jsonb_build_object('secondSubject', previous.value -> 'secondSubject') else '{}'::jsonb end
      || case when not (item.value ? 'secondDetails') and previous.value ? 'secondDetails'
           then jsonb_build_object('secondDetails', previous.value -> 'secondDetails') else '{}'::jsonb end
      || case when not (item.value ? 'durationMinutes') and previous.value ? 'durationMinutes'
           then jsonb_build_object('durationMinutes',previous.value->'durationMinutes') else '{}'::jsonb end
      || case when not (item.value ? 'secondDurationMinutes') and previous.value ? 'secondDurationMinutes'
           then jsonb_build_object('secondDurationMinutes',previous.value->'secondDurationMinutes') else '{}'::jsonb end
      order by (item.value ->> 'dayOfWeek')::smallint
    ) into normalized
    from jsonb_array_elements(normalized) as item(value)
    left join lateral (
      select value from jsonb_array_elements(original_routines)
      where (value ->> 'dayOfWeek')::smallint = (item.value ->> 'dayOfWeek')::smallint
      limit 1
    ) previous on true;
  end if;

  saved := public.save_weekly_plan_v4(
    target_plan_id, target_student_id, target_week_start,
    target_title, target_notes, target_status, target_items
  );

  update public.weekly_plans
  set routines = normalized
  where id = saved
    and counselor_id = (select auth.uid());

  if saved_links <> '[]'::jsonb then
    -- The new publisher carries sourceItemId even where v3 replaces a future
    -- ID. Legacy callers do not. Prefer exact source identity when available;
    -- never spread one link onto multiple identical exam boxes.
    for link in select value from jsonb_array_elements(saved_links) loop
      -- Today's retained row already has its link. Matching another identical
      -- unlinked row here would silently grant access to the wrong exam.
      if exists(select 1 from public.weekly_plan_items i where i.id=(link->>'id')::uuid and i.plan_id=saved) then continue; end if;
      if has_source_ids then
        select count(*)::integer into mapping_count from jsonb_array_elements(target_items) x where x->>'sourceItemId'=link->>'id';
        if mapping_count > 1 then raise exception 'Ambiguous exam source identity' using errcode='PZ002'; end if;
        select count(*)::integer,(array_agg(i.id))[1] into candidate_count,candidate_id
        from jsonb_array_elements(target_items) with ordinality x(value,position)
        join public.weekly_plan_items i on i.plan_id=saved and i.sort_order=x.position-1
        where x.value->>'sourceItemId'=link->>'id' and i.activity_type::text='exam'
          and i.day_of_week=(link->>'day')::smallint and i.subject=link->>'subject'
          and coalesce(i.chapter,'')=link->>'chapter' and i.linked_exam_id is null;
        if mapping_count > 0 and candidate_count <> 1 then raise exception 'Exam source identity changed' using errcode='PZ002'; end if;
      else
        select count(*)::integer,(array_agg(i.id))[1] into candidate_count,candidate_id
        from public.weekly_plan_items i where i.plan_id=saved and i.activity_type::text='exam' and i.linked_exam_id is null
          and i.day_of_week=(link->>'day')::smallint and i.subject=link->>'subject' and coalesce(i.chapter,'')=link->>'chapter';
        -- A legacy payload has no source IDs. If more than one old link has
        -- this identity, or more than one candidate exists, matching is unsafe.
        if candidate_count > 1 or (candidate_count > 0 and (select count(*) from jsonb_array_elements(saved_links) x
          where x->>'day'=link->>'day' and x->>'subject'=link->>'subject' and x->>'chapter'=link->>'chapter'
            and not exists(select 1 from public.weekly_plan_items i where i.id=(x->>'id')::uuid and i.plan_id=saved)) > 1)
        then raise exception 'Ambiguous exam boxes; reopen and review the plan' using errcode='PZ002'; end if;
      end if;
      if candidate_count=1 and exists(select 1 from public.exams e where e.id=(link->>'exam')::uuid) then
        update public.weekly_plan_items set linked_exam_id=(link->>'exam')::uuid where id=candidate_id;
      end if;
    end loop;
  end if;

  return saved;
end;
$function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v6(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb, target_routines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare saved uuid; item jsonb; item_index integer := 0; publisher text; changed integer;
begin
  if target_items is null or jsonb_typeof(target_items) <> 'array' then
    raise exception 'Invalid items';
  end if;
  for item in select value from jsonb_array_elements(target_items) loop
    publisher := nullif(btrim(item->>'recommendedPublisher'), '');
    if publisher is not null and (
      char_length(publisher) > 80 or publisher ~ '[[:cntrl:]]'
      or item->>'preparationTrack' is distinct from 'konkur'
      or item->>'activityType' not in ('lesson', 'practice_tests', 'review', 'homework')
    ) then raise exception 'Invalid Konkur publisher'; end if;
  end loop;

  saved := public.save_weekly_plan_v5(
    target_plan_id, target_student_id, target_week_start,
    target_title, target_notes, target_status, target_items, target_routines
  );
  for item in select value from jsonb_array_elements(target_items) loop
    publisher := nullif(btrim(item->>'recommendedPublisher'), '');
    update public.weekly_plan_items i
    set recommended_publisher = publisher
    where i.plan_id = saved
      and i.sort_order = item_index
      and i.day_of_week = (item->>'dayOfWeek')::smallint
      and exists (select 1 from public.weekly_plans p
                  where p.id = saved and p.counselor_id = (select auth.uid()));
    get diagnostics changed = row_count;
    if changed <> 1 then raise exception 'Publisher item mapping failed'; end if;
    item_index := item_index + 1;
  end loop;
  return saved;
end; $function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v7(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb, target_routines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform pg_catalog.set_config('nova.edit_published_today','on',true);
 return public.save_weekly_plan_v6(target_plan_id,target_student_id,target_week_start,target_title,target_notes,target_status,target_items,target_routines);
end; $function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v8(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb, target_routines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare original_status public.content_status;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Only counselors can save plans';
  end if;
  if target_plan_id is not null then
    select p.status into original_status from public.weekly_plans p
    where p.id = target_plan_id and p.counselor_id = (select auth.uid())
      and p.student_id = target_student_id and p.week_start = target_week_start
    for update;
  end if;
  if original_status = 'published'::public.content_status and jsonb_typeof(target_items) = 'array' then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text, 73033));
    delete from public.weekly_plan_items i
    where i.plan_id = target_plan_id
      and target_week_start + i.day_of_week = timezone('Asia/Tehran', now())::date
      and i.linked_exam_id is not null
      and not exists (
        select 1 from jsonb_array_elements(target_items) submitted
        where submitted.value->>'id' = i.id::text
          and (submitted.value->>'dayOfWeek')::smallint = i.day_of_week
      )
      and not exists (select 1 from public.weekly_plan_item_completions c where c.item_id = i.id);
  end if;
  return public.save_weekly_plan_v7(
    target_plan_id, target_student_id, target_week_start,
    target_title, target_notes, target_status, target_items, target_routines
  );
end; $function$;

CREATE OR REPLACE FUNCTION public.save_weekly_plan_v9(target_plan_id uuid, target_student_id uuid, target_week_start date, target_title text, target_notes text, target_status content_status, target_items jsonb, target_routines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare item jsonb; subject_value text; provider text;
begin
  if jsonb_typeof(target_items) is distinct from 'array' then
    raise exception 'Invalid items';
  end if;
  for item in select value from jsonb_array_elements(target_items) loop
    if item->>'activityType' = 'external_simulation_exam' then
      subject_value := item->>'subject';
      provider := substring(subject_value from char_length('آزمون شبیه‌ساز · ') + 1);
      if subject_value is null
        or left(subject_value, char_length('آزمون شبیه‌ساز · ')) <> 'آزمون شبیه‌ساز · '
        or char_length(provider) not between 2 and 60
        or provider <> btrim(provider) or subject_value ~ '[[:cntrl:]]'
        or coalesce(item->>'chapter', '') <> ''
        or item->>'targetTestCount' is not null
        or item->>'sourceGrade' is not null
        or item->>'preparationTrack' is distinct from 'konkur'
        or item->>'examYear' is not null
        or item->>'recommendedPublisher' is not null
      then raise exception 'Invalid external simulation provider or metadata'; end if;
    end if;
  end loop;
  return public.save_weekly_plan_v8(
    target_plan_id, target_student_id, target_week_start, target_title,
    target_notes, target_status, target_items, target_routines
  );
end; $function$;

CREATE OR REPLACE FUNCTION public.search_exam_students(search_text text DEFAULT ''::text, page_offset integer DEFAULT 0, page_size integer DEFAULT 51)
 RETURNS TABLE(id uuid, full_name text, grade smallint, study_field text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then raise exception 'Only exam designers can search students' using errcode='42501';end if;
 return query select p.id,p.full_name,p.grade,p.study_field::text from public.profiles p where p.role='student'
 and exists(select 1 from public.counselor_students cs join public.profiles c on c.id=cs.counselor_id and c.role='counselor' where cs.student_id=p.id)
 and strpos(private.normalize_student_name(p.full_name),trim(private.normalize_student_name(left(coalesce(search_text,''),100))))>0
 order by p.full_name,p.id limit greatest(1,least(coalesce(page_size,51),51)) offset greatest(0,coalesce(page_offset,0));
end $function$;

CREATE OR REPLACE FUNCTION public.service_student_login_challenge_consume(challenge_id uuid, actor uuid, session uuid, verified_email text, digest text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare c private.student_login_challenges%rowtype;
begin
 select * into c from private.student_login_challenges where id=challenge_id for update;
 if c.id is null or c.actor_id<>actor or c.session_id<>session or c.email<>verified_email
    or c.state<>'pending' or c.expires_at<=now() or c.attempts>=5
    or not exists (select 1 from private.super_admins s join public.profiles p on p.id=s.user_id
      join auth.users u on u.id=s.user_id where s.user_id=actor and p.role='admin'
      and u.email_confirmed_at is not null and u.email=verified_email) then return null; end if;
 if c.code_digest<>digest then
   update private.student_login_challenges set attempts=attempts+1,
     state=case when attempts+1>=5 then 'failed' else state end where id=c.id;
   return null;
 end if;
 if c.action='create' then
   if exists(select 1 from auth.users where phone=c.phone) then
     update private.student_login_challenges set state='failed',finished_at=now() where id=c.id; return null;
   end if;
 else
   perform 1 from public.profiles p join auth.users u on u.id=p.id
     where p.id=c.target_id and p.role='student' and u.phone=c.phone
       and (c.action not in ('confirm','password_confirm') or u.phone_confirmed_at is null)
     for update of p,u;
   if not found then update private.student_login_challenges set state='failed',finished_at=now() where id=c.id; return null; end if;
 end if;
 update private.student_login_challenges set state='running' where id=c.id;
 return pg_catalog.jsonb_build_object('action',c.action,'phone',c.phone,'target_id',c.target_id);
end;$function$;

CREATE OR REPLACE FUNCTION public.service_student_login_challenge_finish(challenge_id uuid, succeeded boolean, created_user_id uuid DEFAULT NULL::uuid, attempted boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare c private.student_login_challenges%rowtype;
begin
 select * into c from private.student_login_challenges where id=challenge_id and state='running' for update;
 if c.id is null then raise exception 'Challenge not running'; end if;
 if succeeded and c.action='create' then
   update public.profiles p set phone='0'||pg_catalog.substr(c.phone,3)
   from auth.users u where p.id=created_user_id and u.id=p.id and p.role='student' and u.phone=c.phone;
   if not found then raise exception 'New student profile not ready'; end if;
   update private.student_login_challenges set target_id=created_user_id where id=c.id;
 end if;
 update private.student_login_challenges set state=case when succeeded then 'success' when attempted then 'unknown' else 'failed' end,finished_at=now()
 where id=challenge_id;
end;$function$;

CREATE OR REPLACE FUNCTION public.service_student_login_challenge_start(challenge_id uuid, actor uuid, session uuid, verified_email text, operation text, target_phone text, target uuid, digest text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not exists (select 1 from private.super_admins s join public.profiles p on p.id=s.user_id
  join auth.users u on u.id=s.user_id where s.user_id=actor and p.role='admin'
  and u.email_confirmed_at is not null and u.email=verified_email) then return false; end if;
 if operation not in ('create','password','confirm','password_confirm') or target_phone !~ '^989[0-9]{9}$' or digest !~ '^[a-f0-9]{64}$' then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(actor::text,91947));
 if exists (select 1 from private.student_login_challenges where actor_id=actor and created_at > now()-interval '60 seconds')
   or (select count(*) from private.student_login_challenges where actor_id=actor and created_at > now()-interval '1 hour') >= 10 then return false; end if;
 if operation='create' then
   if target is not null or exists(select 1 from auth.users where phone=target_phone) then return false; end if;
 else
   if not exists(select 1 from auth.users u join public.profiles p on p.id=u.id
      where u.id=target and u.phone=target_phone and p.role='student'
      and (operation not in ('confirm','password_confirm') or u.phone_confirmed_at is null)) then return false; end if;
 end if;
 update private.student_login_challenges set state='failed',finished_at=now() where actor_id=actor and state='pending';
 insert into private.student_login_challenges(id,actor_id,session_id,email,action,phone,target_id,code_digest)
 values(challenge_id,actor,session,verified_email,operation,target_phone,target,digest);
 return true;
end;$function$;

CREATE OR REPLACE FUNCTION public.set_designer_exam_explanation(target_exam_id uuid, target_booklet_id uuid, target_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare cleaned text:=nullif(trim(coalesce(target_url,'')),'');
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role
    or not exists(select 1 from public.exams e where e.id=target_exam_id and e.counselor_id=(select auth.uid()))
 then raise exception 'Exam not found' using errcode='42501'; end if;
 if cleaned is not null and (length(cleaned)>2048 or left(cleaned,8)<>'https://')
 then raise exception 'Invalid explanation PDF'; end if;
 update public.exam_booklets set explanation_pdf_url=cleaned
 where id=target_booklet_id and exam_id=target_exam_id;
 if not found then raise exception 'Booklet not found' using errcode='42501'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.set_performance_debug_access(target_user_id uuid, enabled boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not private.is_super_admin() then raise exception 'Super administrator required' using errcode='42501'; end if;
 if target_user_id is null or enabled is null then raise exception 'Invalid input'; end if;
 if enabled then
  if not exists(select 1 from public.profiles where id=target_user_id and role in ('admin','content_manager')) then raise exception 'Admin or content manager account required'; end if;
  insert into private.performance_debug_access(user_id,expires_at) values(target_user_id,now()+interval '1 hour') on conflict(user_id) do update set expires_at=excluded.expires_at;
 else
  delete from private.performance_debug_access where user_id=target_user_id;
 end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$ begin new.updated_at = now(); return new; end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_completed(target_item_id uuid, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
begin
  if (select private.current_user_role())
    is distinct from 'student'::public.app_role
  then
    raise exception 'Only students can update plan progress';
  end if;

  select plan.student_id
  into target_student_id
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published';

  if target_student_id is null then
    raise exception 'Published plan item not found';
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions (
      item_id,
      student_id,
      completed_at,
      checked_at
    )
    values (
      target_item_id,
      target_student_id,
      now(),
      now()
    )
    on conflict (item_id) do update set
      completed_at = excluded.completed_at;
  else
    delete from public.weekly_plan_item_completions
    where item_id = target_item_id
      and student_id = target_student_id;
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer, target_completed_minutes integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if target_completed is null then raise exception 'Completion state is required'; end if;
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can update plan progress';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type into target_student_id, target_activity
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and plan.week_start + item.day_of_week <= tehran_today;
  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if not target_completed and (target_completed_test_count is not null or target_completed_minutes is not null) then
    raise exception 'Clear values when removing progress';
  end if;
  if target_activity = 'practice_tests'::public.study_activity_type then
    if target_completed_minutes is not null then raise exception 'Test boxes accept only a test count'; end if;
    if target_completed_test_count is not null and target_completed_test_count not between 1 and 5000 then
      raise exception 'Test count must be between 1 and 5000';
    end if;
  else
    if target_completed_test_count is not null then raise exception 'Test count is only supported for test activities'; end if;
    if target_completed_minutes is not null and target_completed_minutes not between 1 and 1440 then
      raise exception 'Study minutes must be between 1 and 1440';
    end if;
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions
      (item_id,student_id,completed_at,checked_at,completed_test_count,completed_minutes)
    values (target_item_id,target_student_id,now(),now(),target_completed_test_count::smallint,target_completed_minutes::smallint)
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count,
      completed_minutes = case when target_activity = 'practice_tests'::public.study_activity_type and weekly_plan_item_completions.test_duration_recorded then weekly_plan_item_completions.completed_minutes else excluded.completed_minutes end;
      -- checked_at deliberately retains the first tick time on edits.
  else
    delete from public.weekly_plan_item_completions
    where item_id=target_item_id and student_id=target_student_id;
  end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  target_test_goal smallint;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if (select private.current_user_role())
    is distinct from 'student'::public.app_role
  then
    raise exception 'Only students can update plan progress';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type, item.target_test_count
  into target_student_id, target_activity, target_test_goal
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and plan.week_start + item.day_of_week <= tehran_today;

  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if target_activity = 'practice_tests'::public.study_activity_type
    and target_completed
    and (
      target_test_goal is null
      or target_completed_test_count is null
      or target_completed_test_count not between 1 and 5000
    )
  then
    raise exception 'Completed test count is required';
  end if;

  if target_activity <> 'practice_tests'::public.study_activity_type
    and target_completed_test_count is not null
  then
    raise exception 'Test count is only supported for test activities';
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions (
      item_id,
      student_id,
      completed_at,
      checked_at,
      completed_test_count
    )
    values (
      target_item_id,
      target_student_id,
      now(),
      now(),
      case
        when target_activity = 'practice_tests'::public.study_activity_type
          then target_completed_test_count::smallint
        else null
      end
    )
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count;
      -- checked_at is deliberately not updated: the first tick stays auditable.
  else
    delete from public.weekly_plan_item_completions
    where item_id = target_item_id
      and student_id = target_student_id;
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress_with_duration(target_item_id uuid, target_completed boolean, target_completed_test_count integer, target_completed_minutes integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare target_activity public.study_activity_type;
begin
  if target_completed_minutes is not null and target_completed_minutes not between 1 and 1440 then
    raise exception 'Study minutes must be between 1 and 1440';
  end if;
  select activity_type into target_activity from public.weekly_plan_items where id=target_item_id;
  if target_activity = 'practice_tests'::public.study_activity_type then
    if not target_completed and target_completed_minutes is not null then raise exception 'Clear values when removing progress'; end if;
    perform public.set_weekly_plan_item_progress(target_item_id,target_completed,target_completed_test_count,null);
    if target_completed then
      update public.weekly_plan_item_completions
      set completed_minutes=target_completed_minutes::smallint,test_duration_recorded=true
      where item_id=target_item_id and student_id=(select auth.uid());
    end if;
  else
    perform public.set_weekly_plan_item_progress(target_item_id,target_completed,target_completed_test_count,target_completed_minutes);
  end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_routine_progress(target_plan_id uuid, target_day integer, target_slot integer, target_subject text, target_details text, target_completed boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform private.check_routine_duration(target_plan_id,target_day,target_slot,null);
 perform private.set_weekly_routine_progress_internal(target_plan_id,target_day,target_slot,target_subject,target_details,target_completed);
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_routine_progress_v2(target_plan_id uuid, target_day integer, target_slot integer, target_subject text, target_details text, target_completed boolean, target_duration integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if target_duration is not null and target_duration not between 1 and 1440 then raise exception 'Invalid routine duration' using errcode='22023'; end if;
 perform private.check_routine_duration(target_plan_id,target_day,target_slot,target_duration);
 perform private.set_weekly_routine_progress_internal(target_plan_id,target_day,target_slot,target_subject,target_details,target_completed);
end; $function$;

CREATE OR REPLACE FUNCTION public.sheet_export_snapshot(hash_value text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare credential public.google_sheet_export_tokens%rowtype;students jsonb;subject_name text;
begin
 select * into credential from public.google_sheet_export_tokens t where t.token_hash=hash_value and t.revoked_at is null and t.expires_at>now();
 if credential.id is null or credential.scope <> 'admin' then raise exception 'Invalid export credential' using errcode='28000';end if;
 if not exists(select 1 from public.profiles issuer where issuer.id=credential.issued_by and issuer.role='admin') then raise exception 'Invalid export credential' using errcode='28000';end if;
 select p.full_name into subject_name from public.profiles p where p.id=credential.subject_id and p.role::text=credential.scope;
 if not found or (credential.scope='counselor' and not exists(select 1 from public.counselor_profiles c where c.user_id=credential.subject_id and c.approval_status='approved'))then raise exception 'Invalid export credential' using errcode='28000';end if;
 select coalesce(jsonb_agg(jsonb_build_object('student_id',p.id,'full_name',p.full_name,'phone',coalesce(r.phone,p.phone),'telegram_id',r.telegram_id,'grade',p.grade,'study_field',p.study_field,'province',r.province,'city',r.city,'registration_status',p.registration_status,'receipt_name',r.receipt_name,'has_receipt',r.receipt_path is not null,'counselor_name',(select string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students a join public.profiles c on c.id=a.counselor_id where a.student_id=p.id and (credential.scope='admin' or a.counselor_id=credential.subject_id))) order by p.created_at desc,p.id),'[]'::jsonb) into students from public.profiles p left join public.student_registrations r on r.student_id=p.id where p.role='student' and (credential.scope='admin' or exists(select 1 from public.counselor_students a where a.student_id=p.id and a.counselor_id=credential.subject_id));
 return jsonb_build_object('schema_version',1,'scope',credential.scope,'subject_id',credential.subject_id,'subject_name',subject_name,'expires_at',credential.expires_at,'generated_at',now(),'students',students);
end;$function$;

CREATE OR REPLACE FUNCTION public.student_box_exam_windows()
 RETURNS TABLE(exam_id uuid, starts_at timestamp with time zone, ends_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'student'::public.app_role
  then raise exception 'Student only' using errcode = '42501'; end if;
  return query
  select distinct item.linked_exam_id, box.starts_at, box.ends_at
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  join public.exams exam on exam.id = item.linked_exam_id
  cross join lateral private.box_exam_window(exam.id, (select auth.uid())) box
  where plan.student_id = (select auth.uid()) and plan.status = 'published'
    and item.activity_type::text = 'exam' and exam.status = 'published'
    and private.student_can_access_exam(exam.id, (select auth.uid()));
end;
$function$;

CREATE OR REPLACE FUNCTION public.student_dashboard_page(page_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); active boolean; result jsonb;
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then raise exception 'Student only' using errcode='42501'; end if;
 if page_offset is null or page_offset<0 then raise exception 'Invalid offset'; end if;
 select p.registration_status='active' into active from public.profiles p where p.id=me;
 if not coalesce(active,false) then
  return jsonb_build_object('student_id',me,'active',false,'plans','[]'::jsonb,'completions','[]'::jsonb,'has_more',false);
 end if;
 with selected as materialized (
  select p.id,p.title,p.week_start,p.notes,p.routines from public.weekly_plans p
  where p.student_id=me and p.status='published'
  order by p.week_start desc,p.id limit 201 offset page_offset
 ), page as materialized (
  select * from selected order by week_start desc,id limit 200
 )
 select jsonb_build_object(
  'student_id',me,'active',true,
  'plans',coalesce((select jsonb_agg(jsonb_build_object(
   'id',p.id,'title',p.title,'week_start',p.week_start,'notes',p.notes,'routines',p.routines,
   'weekly_plan_items',coalesce((select jsonb_agg(jsonb_build_object(
    'id',i.id,'plan_id',i.plan_id,'day_of_week',i.day_of_week,'duration_minutes',i.duration_minutes,
    'subject',i.subject,'chapter',i.chapter,'activity_type',i.activity_type,'target_test_count',i.target_test_count,
    'details',i.details,'recommended_publisher',i.recommended_publisher,'sort_order',i.sort_order,'source_grade',i.source_grade,
    'preparation_track',i.preparation_track,'exam_year',i.exam_year,
    'linked_exam_id',(select e.id from public.exams e where e.id=i.linked_exam_id and e.status='published' limit 1)
   ) order by i.sort_order,i.id) from public.weekly_plan_items i where i.plan_id=p.id),'[]'::jsonb)
  ) order by p.week_start desc,p.id) from page p),'[]'::jsonb),
  'completions',coalesce((select jsonb_agg(jsonb_build_object(
   'item_id',c.item_id,'completed_at',c.completed_at,'completed_test_count',c.completed_test_count,'completed_minutes',c.completed_minutes,'test_duration_recorded',c.test_duration_recorded
  ) order by c.item_id) from public.weekly_plan_item_completions c
  where c.student_id=me and exists(select 1 from public.weekly_plan_items i join page p on p.id=i.plan_id where i.id=c.item_id)),'[]'::jsonb),
  'has_more',(select count(*)>200 from selected)
 ) into result;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.student_exam_extensions()
 RETURNS TABLE(exam_id uuid, extension_id uuid, starts_at timestamp with time zone, ends_at timestamp with time zone, generation integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'student'::public.app_role
     or not private.student_services_active((select auth.uid()))
  then raise exception 'Student only' using errcode = '42501'; end if;
  return query
  select extension.exam_id, extension.id, extension.starts_at, extension.ends_at, extension.generation
  from public.exam_extensions extension
  join public.exams exam on exam.id = extension.exam_id
  where extension.student_id = (select auth.uid())
    and exam.status = 'published' and exam.mode = 'booklet'
    and private.student_can_access_exam(exam.id, (select auth.uid()))
    and not exists (
      select 1 from public.exam_attempts attempt
      where attempt.exam_id = exam.id and attempt.student_id = (select auth.uid())
        and attempt.submitted_at is not null
    )
  order by extension.starts_at, extension.exam_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.student_exam_review(target_exam_id uuid)
 RETURNS TABLE(booklet_id uuid, booklet_title text, pdf_url text, explanation_pdf_url text, sort_order smallint, question_number integer, student_choice integer, correct_choice integer, answer_status text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then
  raise exception 'Only students can review their own submitted exam' using errcode = '42501';
 end if;
 if not exists (
  select 1 from public.exams e join public.exam_attempts a on a.exam_id=e.id
  where e.id=target_exam_id and e.mode='booklet' and e.status='published'
   and a.student_id=(select auth.uid()) and a.submitted_at is not null
   and private.student_has_submitted_exam(e.id,(select auth.uid()))
 ) then raise exception 'Submitted exam is not available' using errcode='42501'; end if;
 return query
 select b.id,b.title,b.pdf_url,b.explanation_pdf_url,b.sort_order,q.number,choices.selected,choices.key,
  case when choices.selected is null then 'unanswered'
   when choices.key is null then 'ungraded'
   when choices.selected=choices.key then 'correct' else 'incorrect' end
 from public.exam_booklets b
 join public.exam_attempts a on a.exam_id=b.exam_id and a.student_id=(select auth.uid())
 cross join lateral generate_series(b.start_question_number::integer,b.end_question_number::integer) q(number)
 cross join lateral (select
  case when (a.answers->>q.number::text) ~ '^[1-4]$' then (a.answers->>q.number::text)::integer end as selected,
  case when (b.key_answers->>q.number::text) ~ '^[1-4]$' then (b.key_answers->>q.number::text)::integer end as key
 ) choices
 where b.exam_id=target_exam_id order by b.sort_order,q.number;
end; $function$;

CREATE OR REPLACE FUNCTION public.student_exam_subject_history(target_student_id uuid, target_limit integer DEFAULT 6)
 RETURNS TABLE(exam_id uuid, exam_title text, starts_at timestamp with time zone, subject_title text, percentage numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 with recent as (
 select a.exam_id,a.answers,e.title,e.starts_at from public.exam_attempts a join public.exams e on e.id=a.exam_id
 where a.student_id=target_student_id and (
 ((select private.current_user_role())='student' and target_student_id=(select auth.uid()) and private.student_report_available(e.id,target_student_id)) or
 ((select private.current_user_role())='counselor' and exists(select 1 from public.counselor_students cs where cs.counselor_id=(select auth.uid()) and cs.student_id=target_student_id)))
 order by e.starts_at desc limit greatest(1,least(coalesce(target_limit,6),12))
 ), scores as (
 select r.exam_id,r.title,r.starts_at,subject->>'title' as subject_title,min(b.sort_order) as subject_order,
 count(*) as total,
 count(*) filter(where (r.answers->>q.number::text)~'^[1-4]$' and (b.key_answers->>q.number::text)~'^[1-4]$' and (r.answers->>q.number::text)=(b.key_answers->>q.number::text)) as correct,
 count(*) filter(where (r.answers->>q.number::text)~'^[1-4]$' and (b.key_answers->>q.number::text)~'^[1-4]$' and (r.answers->>q.number::text)<>(b.key_answers->>q.number::text)) as incorrect
 from recent r join public.exam_booklets b on b.exam_id=r.exam_id
 cross join lateral jsonb_array_elements(case when jsonb_array_length(b.subject_ranges)>0 then b.subject_ranges else jsonb_build_array(jsonb_build_object('title',b.title,'start',b.start_question_number,'end',b.end_question_number)) end) subject
 cross join lateral generate_series((subject->>'start')::integer,(subject->>'end')::integer) q(number)
 group by r.exam_id,r.title,r.starts_at,subject->>'title'
 ) select s.exam_id,s.title,s.starts_at,s.subject_title,round(((s.correct*3-s.incorrect)*100.0)/nullif(s.total*3,0),2)
 from scores s order by s.starts_at,s.subject_order,s.subject_title;
$function$;

CREATE OR REPLACE FUNCTION public.student_exam_subject_progress(target_student_id uuid, target_exam_id uuid, target_limit integer DEFAULT 6)
 RETURNS TABLE(exam_id uuid, exam_title text, starts_at timestamp with time zone, subject_title text, percentage numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with eligible as (
    select a.exam_id, a.answers, e.title, e.starts_at
    from public.exam_attempts a
    join public.exams e on e.id = a.exam_id
    where a.student_id = target_student_id
      and a.submitted_at is not null
      and e.status = 'published'
      and e.starts_at <= (select cutoff.starts_at from public.exams cutoff where cutoff.id = target_exam_id)
      and (
        ((select private.current_user_role()) = 'student'
          and target_student_id = (select auth.uid())
          and private.student_report_available(e.id, target_student_id))
        or
        ((select private.current_user_role()) = 'counselor'
          and exists (select 1 from public.counselor_students cs
                      where cs.counselor_id = (select auth.uid()) and cs.student_id = target_student_id))
      )
  ), ranges as (
    select e.exam_id, e.answers, e.title, e.starts_at, b.key_answers,
           btrim(subject.value->>'title') as subject_title,
           (subject.value->>'start')::integer as first_question,
           (subject.value->>'end')::integer as last_question
    from eligible e
    join public.exam_booklets b on b.exam_id = e.exam_id
    cross join lateral jsonb_array_elements(
      case when jsonb_array_length(b.subject_ranges) > 0 then b.subject_ranges
      else jsonb_build_array(jsonb_build_object('title', b.title, 'start', b.start_question_number, 'end', b.end_question_number)) end
    ) subject(value)
    -- Generic booklet names are not evidence of a subject. Explicit ranges
    -- remain usable; a named single-subject booklet keeps its legacy fallback.
    where nullif(btrim(subject.value->>'title'), '') is not null
      and (jsonb_array_length(b.subject_ranges) > 0 or btrim(b.title) !~ '^دفترچه([[:space:]‌0-9۰-۹۱۲۳۴۵۶۷۸۹]|$)')
  ), subject_exams as (
    select distinct r.exam_id, r.title, r.starts_at, r.subject_title from ranges r
  ), ranked as (
    select se.*, row_number() over (partition by se.subject_title order by se.starts_at desc, se.exam_id desc) as rank
    from subject_exams se
  ), scores as (
    select r.exam_id, r.title, r.starts_at, r.subject_title,
           count(*) as total,
           count(*) filter (where (r.answers->>q.number::text) ~ '^[1-4]$' and (r.key_answers->>q.number::text) ~ '^[1-4]$' and (r.answers->>q.number::text) = (r.key_answers->>q.number::text)) as correct,
           count(*) filter (where (r.answers->>q.number::text) ~ '^[1-4]$' and (r.key_answers->>q.number::text) ~ '^[1-4]$' and (r.answers->>q.number::text) <> (r.key_answers->>q.number::text)) as incorrect
    from ranges r
    join ranked chosen on chosen.exam_id = r.exam_id and chosen.subject_title = r.subject_title
      and chosen.rank <= greatest(1, least(coalesce(target_limit, 6), 12))
    cross join lateral generate_series(r.first_question, r.last_question) q(number)
    group by r.exam_id, r.title, r.starts_at, r.subject_title
  )
  select s.exam_id, s.title, s.starts_at, s.subject_title,
         round((s.correct * 3 - s.incorrect) * 100.0 / nullif(s.total * 3, 0), 2)
  from scores s
  order by s.subject_title, s.starts_at, s.exam_id;
$function$;

CREATE OR REPLACE FUNCTION public.student_renewal_receipt(target_request_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare p text;
begin
 select receipt_path into p from private.student_renewal_requests where id=target_request_id and (student_id=(select auth.uid()) or (select private.current_user_role())='admin'::public.app_role);
 if p is null then raise exception 'Receipt unavailable' using errcode='42501';end if;return p;
end;$function$;

CREATE OR REPLACE FUNCTION public.student_renewal_status()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s record;
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then raise exception 'Student only' using errcode='42501'; end if;
 select * into s from private.student_renewal_state((select auth.uid()));
 return jsonb_build_object('plans_since',s.plans_since,'state',s.state);
end;$function$;

CREATE OR REPLACE FUNCTION public.study_budget_catalog(target_student uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if private.study_budget_access(target_student) is distinct from 'counselor' then raise exception 'Not allowed' using errcode = '42501'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('subject', g.subject, 'grade', g.grade, 'chapters', g.chapters) order by g.grade, g.subject)
  from (select r.subject, r.grade, jsonb_agg(r.chapter order by r.first_page nulls last, r.chapter_no nulls last, r.chapter) as chapters
        from private.study_budget_catalog_rows(target_student) r group by r.subject, r.grade) g), '[]'::jsonb);
end; $function$;

CREATE OR REPLACE FUNCTION public.study_budget_get(target_student uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare access text := private.study_budget_access(target_student); b private.study_budgets; result jsonb;
begin
 if access is null then raise exception 'Not allowed' using errcode = '42501'; end if;
 select * into b from private.study_budgets where student_id = target_student and superseded_at is null;
 if b.id is null then return null; end if;
 with ticks as (
  select i.subject, i.source_grade, i.chapter, (p.week_start + i.day_of_week)::date as day,
         coalesce(c.completed_minutes, i.duration_minutes)::integer as minutes,
         case when i.activity_type = 'practice_tests' then coalesce(c.completed_test_count, i.target_test_count, 0) else 0 end::integer as tests
  from public.weekly_plan_item_completions c
  join public.weekly_plan_items i on i.id = c.item_id
  join public.weekly_plans p on p.id = i.plan_id
  where c.student_id = target_student and p.student_id = target_student and p.status = 'published'
    and (p.week_start + i.day_of_week) between b.start_date and b.end_date
 )
 select jsonb_build_object(
  'id', b.id, 'start_date', b.start_date, 'end_date', b.end_date, 'updated_at', b.updated_at, 'viewer', access,
  'months', coalesce((select jsonb_agg(jsonb_build_object('index', m.month_index, 'starts_on', m.starts_on, 'ends_on', m.ends_on) order by m.month_index)
             from private.study_budget_months m where m.budget_id = b.id), '[]'::jsonb),
  'entries', coalesce((select jsonb_agg(jsonb_build_object(
      'id', e.id, 'month_index', e.month_index, 'kind', e.kind, 'title', e.title, 'subject', e.subject, 'grade', e.grade,
      'chapters', to_jsonb(e.chapters), 'done_chapters', to_jsonb(e.done_chapters),
      'target_tests', e.target_tests, 'target_minutes', e.target_minutes, 'note', e.note, 'course', e.course,
      'actual_minutes', coalesce(a.minutes, 0), 'actual_tests', coalesce(a.tests, 0),
      'daily', coalesce(d.series, '[]'::jsonb)) order by e.month_index, e.kind = 'review', e.sort_order, e.id)
     from private.study_budget_entries e
     join private.study_budget_months m on m.budget_id = e.budget_id and m.month_index = e.month_index
     left join lateral (
      select sum(t.minutes)::bigint as minutes, sum(t.tests)::bigint as tests from ticks t
      where t.subject = e.subject and t.source_grade = e.grade and t.day between m.starts_on and m.ends_on
        and (cardinality(e.chapters) = 0 or t.chapter = any(e.chapters))
     ) a on true
     -- Same ticks, per day: one point for each day in the month that has a tick,
     -- carrying the running (cumulative) minutes/tests up to and including that
     -- day, so the last point equals actual_minutes/actual_tests.
     left join lateral (
      select jsonb_agg(jsonb_build_object('day', g.day, 'minutes', g.cum_minutes, 'tests', g.cum_tests) order by g.day) as series
      from (
       select x.day, sum(x.minutes) over w as cum_minutes, sum(x.tests) over w as cum_tests
       from (select t.day, sum(t.minutes)::bigint as minutes, sum(t.tests)::bigint as tests from ticks t
             where t.subject = e.subject and t.source_grade = e.grade and t.day between m.starts_on and m.ends_on
               and (cardinality(e.chapters) = 0 or t.chapter = any(e.chapters))
             group by t.day) x
       window w as (order by x.day rows between unbounded preceding and current row)
      ) g
     ) d on true
     where e.budget_id = b.id), '[]'::jsonb)
 ) into result;
 return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.study_budget_remove(target_student uuid, base_budget uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if private.study_budget_access(target_student) is distinct from 'counselor' then raise exception 'Not allowed' using errcode = '42501'; end if;
 update private.study_budgets set superseded_at = now() where student_id = target_student and superseded_at is null and id = base_budget;
 if not found then raise exception 'Budget changed elsewhere' using errcode = '40001'; end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.study_budget_save(target_student uuid, base_budget uuid, payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 current_id uuid; new_id uuid; s date; e date; m jsonb; x jsonb; i integer := 0; prev_end date;
 n_months integer; ch text[]; dn text[]; k text; subj text; gr smallint; tt integer; tm integer; ttl text; nt text; crs text;
begin
 if private.study_budget_access(target_student) is distinct from 'counselor' then raise exception 'Not allowed' using errcode = '42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended('study_budget:' || target_student::text, 0));
 select id into current_id from private.study_budgets where student_id = target_student and superseded_at is null;
 if current_id is distinct from base_budget then raise exception 'Budget changed elsewhere' using errcode = '40001'; end if;
 if payload is null or jsonb_typeof(payload) <> 'object' or jsonb_typeof(payload->'months') <> 'array' or jsonb_typeof(payload->'entries') <> 'array'
  or pg_column_size(payload) > 400000 then raise exception 'Invalid budget' using errcode = '22023'; end if;
 begin s := (payload->>'start_date')::date; e := (payload->>'end_date')::date;
 exception when others then raise exception 'Invalid budget dates' using errcode = '22023'; end;
 if s is null or e is null or e <= s or e - s > 450 then raise exception 'Invalid budget dates' using errcode = '22023'; end if;
 n_months := jsonb_array_length(payload->'months');
 if n_months < 1 or n_months > 16 or jsonb_array_length(payload->'entries') > 600 then raise exception 'Invalid budget size' using errcode = '22023'; end if;

 if current_id is not null then
  update private.study_budgets set superseded_at = now() where id = current_id;
 end if;
 insert into private.study_budgets(student_id, counselor_id, start_date, end_date)
  values (target_student, (select auth.uid()), s, e) returning id into new_id;

 prev_end := s - 1;
 for m in select value from jsonb_array_elements(payload->'months') with ordinality t(value, ord) order by ord loop
  if (m->>'index')::integer is distinct from i or (m->>'starts_on')::date is distinct from prev_end + 1 then
   raise exception 'Months must be contiguous' using errcode = '22023'; end if;
  insert into private.study_budget_months(budget_id, month_index, starts_on, ends_on)
   values (new_id, i, (m->>'starts_on')::date, (m->>'ends_on')::date);
  prev_end := (m->>'ends_on')::date; i := i + 1;
 end loop;
 if prev_end is distinct from e - 1 then raise exception 'Months must end the day before the end date' using errcode = '22023'; end if;

 i := 0;
 for x in select value from jsonb_array_elements(payload->'entries') with ordinality t(value, ord) order by ord loop
  k := x->>'kind'; subj := btrim(x->>'subject'); ttl := nullif(btrim(coalesce(x->>'title','')), '');
  nt := nullif(btrim(coalesce(x->>'note','')), '');
  if char_length(nt) > 500 then raise exception 'Budget note too long' using errcode = '22023'; end if;
  crs := nullif(btrim(coalesce(x->>'course','')), '');
  begin gr := (x->>'grade')::smallint; tt := coalesce((x->>'target_tests')::integer, 0); tm := coalesce((x->>'target_minutes')::integer, 0);
  exception when others then raise exception 'Invalid budget entry' using errcode = '22023'; end;
  if jsonb_typeof(coalesce(x->'chapters','[]'::jsonb)) <> 'array' or jsonb_typeof(coalesce(x->'done_chapters','[]'::jsonb)) <> 'array'
   or jsonb_array_length(coalesce(x->'chapters','[]'::jsonb)) > 80 then raise exception 'Invalid budget entry' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct v), '{}') into ch from jsonb_array_elements_text(coalesce(x->'chapters','[]'::jsonb)) v;
  select coalesce(array_agg(distinct v), '{}') into dn from jsonb_array_elements_text(coalesce(x->'done_chapters','[]'::jsonb)) v where v = any(ch);
  if k = 'subject' then ttl := null; else crs := null; end if;
  if crs is not null and not crs = any(array['سالیانه شروع از مرداد','سالیانه شروع از مهر','بیگ بنگ','دوره CPR','فینیتو','نهایی','مینی سالیانه','مرور سریع']) then raise exception 'Unknown course' using errcode = '22023'; end if;
  -- subject/grade must come from this student's catalog, and every chapter from that subject.
  if not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr)
   or exists (select 1 from unnest(ch) c where not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr and r.chapter = c))
  then raise exception 'Subject or chapter is not in the catalog' using errcode = '22023'; end if;
  insert into private.study_budget_entries(budget_id, month_index, kind, title, subject, grade, chapters, done_chapters, target_tests, target_minutes, sort_order, note, course)
   values (new_id, (x->>'month_index')::smallint, k, ttl, subj, gr, ch, dn, tt, tm, i, nt, crs);
  i := i + 1;
 end loop;
 -- The same subject may appear twice in a month only with separate chapters
 -- (e.g. «زیست دوازدهم: فصل ۴» and «زیست جانوری»), so ticks never count twice.
 if exists (select 1 from private.study_budget_entries a join private.study_budget_entries b
   on b.budget_id = a.budget_id and b.month_index = a.month_index and b.subject = a.subject and b.grade = a.grade and b.id > a.id
   where a.budget_id = new_id and a.kind = 'subject' and b.kind = 'subject'
     and (cardinality(a.chapters) = 0 or cardinality(b.chapters) = 0 or a.chapters && b.chapters))
 then raise exception 'Same subject twice in a month needs separate chapters' using errcode = '22023'; end if;
 return new_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.study_budget_set_chapter(target_entry uuid, target_chapter text, target_done boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare st uuid; result text[];
begin
 select b.student_id into st from private.study_budget_entries e join private.study_budgets b on b.id = e.budget_id
  where e.id = target_entry and b.superseded_at is null;
 if st is null or coalesce(private.study_budget_access(st), '') not in ('counselor', 'student') then raise exception 'Not allowed' using errcode = '42501'; end if;
 if target_done is null or target_chapter is null then raise exception 'Invalid chapter' using errcode = '22023'; end if;
 update private.study_budget_entries e set done_chapters = case
   when target_done then (select coalesce(array_agg(distinct c), '{}') from unnest(e.done_chapters || array[target_chapter]) c)
   else array_remove(e.done_chapters, target_chapter) end
  where e.id = target_entry and target_chapter = any(e.chapters)
  returning done_chapters into result;
 if result is null then raise exception 'Chapter is not in this budget row' using errcode = '22023'; end if;
 update private.study_budgets b set updated_at = now() from private.study_budget_entries e where e.id = target_entry and b.id = e.budget_id;
 return to_jsonb(result);
end; $function$;

CREATE OR REPLACE FUNCTION public.submit_booklet_exam(target_exam_id uuid, target_answers jsonb)
 RETURNS TABLE(score numeric, correct_answers smallint, incorrect_answers smallint, unanswered_count smallint, total_questions smallint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if exists(select 1 from public.exams where id=target_exam_id and start_window_ends_at is not null)
 then raise exception 'Use floating exam submission' using errcode='42501'; end if;
 return query select * from private.grade_booklet_exam(target_exam_id,target_answers);
end $function$;

CREATE OR REPLACE FUNCTION public.submit_floating_booklet_exam(target_exam_id uuid, expected_booklet_index integer, target_answers jsonb, use_saved_answers boolean DEFAULT false)
 RETURNS TABLE(score numeric, correct_answers smallint, incorrect_answers smallint, unanswered_count smallint, total_questions smallint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare session public.exam_sessions; booklet public.exam_booklets; stamp timestamptz; deadline timestamptz;
 merged jsonb; q integer; choice text; count_booklets integer;
begin
 perform private.assert_floating_exam_student(target_exam_id);
 if jsonb_typeof(target_answers) is distinct from 'object' then raise exception 'Invalid answers format'; end if;
 select * into session from public.exam_sessions s where s.exam_id=target_exam_id and s.student_id=(select auth.uid()) for update;
 if session.exam_id is null then raise exception 'Exam has not been started'; end if;
 stamp:=clock_timestamp();
 select * into booklet from public.exam_booklets b where b.exam_id=target_exam_id order by b.sort_order offset session.current_booklet_index limit 1;
 select count(*) into count_booklets from public.exam_booklets b where b.exam_id=target_exam_id;
 if booklet.id is null or count_booklets=0 then raise exception 'Invalid booklet index'; end if;
 deadline:=least(session.expires_at,session.booklet_started_at+booklet.duration_minutes*interval '1 minute');
 if not use_saved_answers and expected_booklet_index is distinct from session.current_booklet_index then raise exception 'Booklet state changed'; end if;
 if stamp<session.expires_at and session.current_booklet_index<>count_booklets-1
 then raise exception 'Complete the current booklet first'; end if;
 if use_saved_answers and stamp<least(session.expires_at,case when session.current_booklet_index=count_booklets-1 then deadline else session.expires_at end)
 then raise exception 'Saved-only submission is available after the time expires'; end if;
 merged:=session.answers;
 -- A bounded 30-second network grace accepts the final already-entered payload;
 -- after that, only the checkpointed server answers can be finalized.
 if not use_saved_answers and stamp<=deadline+interval '30 seconds' then
 for q in booklet.start_question_number..booklet.end_question_number loop
 merged:=merged-q::text; choice:=target_answers->>q::text;
 if jsonb_typeof(target_answers->q::text)='number' and choice ~ '^[1-4]$' then merged:=merged||jsonb_build_object(q::text,choice::integer); end if;
 end loop;
 end if;
 update public.exam_sessions s set answers=merged,updated_at=stamp where s.exam_id=target_exam_id and s.student_id=(select auth.uid());
 return query select * from private.grade_booklet_exam(target_exam_id,merged);
end $function$;

CREATE OR REPLACE FUNCTION public.submit_multiple_choice_exam(target_exam_id uuid, target_answers jsonb)
 RETURNS TABLE(score smallint, correct_answers smallint, total_questions smallint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  correct_count integer;
  question_count integer;
begin
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can submit exams';
  end if;
  if not exists (
    select 1 from public.exams exam
    where exam.id = target_exam_id
      and exam.status = 'published'
      and exam.mode = 'multiple_choice'
      and now() >= exam.starts_at
      and now() <= exam.starts_at + make_interval(mins => exam.duration_minutes) + interval '30 seconds'
      and exists (
        select 1 from public.counselor_students assignment
        where assignment.student_id = (select auth.uid())
          and (
            exam.audience = 'all_assigned_students'
            or assignment.counselor_id = exam.counselor_id
          )
      )
  ) then raise exception 'Exam is not available at this time'; end if;
  if jsonb_typeof(target_answers) <> 'object' then raise exception 'Invalid answers'; end if;

  select count(*), count(*) filter (
    where (target_answers->>question.id::text) ~ '^[0-9]+$'
      and (target_answers->>question.id::text)::integer = question.correct_option
  )
  into question_count, correct_count
  from public.exam_questions question
  where question.exam_id = target_exam_id;

  if question_count = 0 then raise exception 'Exam has no questions'; end if;

  insert into public.exam_attempts (
    exam_id, student_id, answers, score, correct_answers, total_questions
  ) values (
    target_exam_id, (select auth.uid()), target_answers,
    round(correct_count * 100.0 / question_count)::smallint,
    correct_count::smallint, question_count::smallint
  );

  return query select
    round(correct_count * 100.0 / question_count)::smallint,
    correct_count::smallint,
    question_count::smallint;
end;
$function$;

CREATE OR REPLACE FUNCTION public.submit_pdf_exam(target_exam_id uuid, target_answer_pdf_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can submit exams';
  end if;
  if target_answer_pdf_url not like 'https://ik.imagekit.io/%' then
    raise exception 'Invalid answer file';
  end if;
  if not exists (
    select 1 from public.exams exam
    where exam.id = target_exam_id
      and exam.status = 'published'
      and exam.mode = 'pdf'
      and now() >= exam.starts_at
      and now() <= exam.starts_at + make_interval(mins => exam.duration_minutes) + interval '30 seconds'
      and exists (
        select 1 from public.counselor_students assignment
        where assignment.student_id = (select auth.uid())
          and (
            exam.audience = 'all_assigned_students'
            or assignment.counselor_id = exam.counselor_id
          )
      )
  ) then raise exception 'Exam is not available at this time'; end if;

  insert into public.exam_attempts (exam_id, student_id, answer_pdf_url)
  values (target_exam_id, (select auth.uid()), target_answer_pdf_url);
end;
$function$;

CREATE OR REPLACE FUNCTION public.submit_student_registration(payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare closed boolean;
begin
  -- Serialize against status changes, including requests from an old open tab.
  select sold_out into closed from private.course_sale_status where singleton for share;
  if closed is distinct from false then raise exception 'Course capacity full' using errcode='P0001'; end if;
  if exists(select 1 from private.course_closed_fields c where c.study_field::text = nullif(payload->>'study_field',''))
  then raise exception 'Course capacity full' using errcode='P0001'; end if;
  perform private.submit_student_registration(payload);
end;
$function$;

CREATE OR REPLACE FUNCTION public.submit_student_renewal(target_quote_id uuid, target_receipt text, target_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); q private.renewal_quotes%rowtype; rid uuid;
begin
 perform private.require_renewal_access();
 perform 1 from public.profiles where id=me for update;
 perform private.require_renewal_access();
 select * into q from private.renewal_quotes where id=target_quote_id and student_id=me for update;
 if not found or q.expires_at<=now() or exists(select 1 from private.student_renewal_requests where quote_id=target_quote_id) then raise exception 'Quote unavailable' using errcode='22023';end if;
 if target_receipt is null or split_part(target_receipt,'/',1)<>me::text or split_part(target_receipt,'/',2)<>'renewal'
  or target_name is null or length(target_name)>150 then raise exception 'Receipt unavailable' using errcode='22023';end if;
 perform 1 from storage.objects where bucket_id='registration-receipts' and name=target_receipt for key share;
 if not found then raise exception 'Receipt unavailable' using errcode='22023';end if;
 insert into private.student_renewal_requests(student_id,quote_id,receipt_path,receipt_name) values(me,q.id,target_receipt,target_name) returning id into rid;
 return rid;
end;$function$;

CREATE OR REPLACE FUNCTION public.super_admin_set_course_offer(p_grade smallint, p_plan text, p_discount_percent smallint, p_monthly_price integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_super_admin() then raise exception 'Super admin only' using errcode='42501'; end if;
  if p_grade not between 9 and 12 or p_plan not in ('base','progress') or p_discount_percent not between 0 and 100 or p_monthly_price not between 0 and 100000000 or p_monthly_price % 10000 <> 0 or p_grade is null or p_plan is null or p_discount_percent is null or p_monthly_price is null then
    raise exception 'Invalid course offer' using errcode='22023';
  end if;
  update private.course_offer_settings set discount_percent=p_discount_percent,monthly_price=p_monthly_price where grade=p_grade and plan=p_plan;
end;
$function$;

CREATE OR REPLACE FUNCTION public.super_admin_set_course_reservation(p_reservation boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_super_admin() then raise exception 'Super admin only' using errcode='42501'; end if;
  if p_reservation is null then raise exception 'Invalid status' using errcode='22023'; end if;
  update private.course_sale_status set reservation=p_reservation, sold_out=false where singleton;
end;
$function$;

CREATE OR REPLACE FUNCTION public.super_admin_set_course_status(p_status text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_super_admin() then raise exception 'Super admin only' using errcode='42501'; end if;
  if p_status is null or p_status not in ('sale','reservation','sold_out') then raise exception 'Invalid status' using errcode='22023'; end if;
  update private.course_sale_status set reservation=(p_status='reservation'), sold_out=(p_status='sold_out') where singleton;
end;
$function$;

CREATE OR REPLACE FUNCTION public.superadmin_student_login_lookup(target_phone text)
 RETURNS TABLE(student_id uuid, full_name text, phone_confirmed boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not private.is_super_admin() then raise exception 'Super admin only' using errcode='42501'; end if;
 if target_phone !~ '^989[0-9]{9}$' then raise exception 'Invalid phone'; end if;
 return query select p.id,p.full_name,u.phone_confirmed_at is not null
  from auth.users u join public.profiles p on p.id=u.id
  where u.phone=target_phone and p.role='student';
end;$function$;

CREATE OR REPLACE FUNCTION public.support_agent_thread(target_thread uuid, after_id bigint DEFAULT 0, message_text text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare msg text:=btrim(message_text);
begin
 if (select private.current_user_role()) is distinct from 'support_agent'::public.app_role then raise exception 'Support only' using errcode='42501';end if;
 if after_id is null or after_id<0 then raise exception 'Invalid cursor';end if;
 perform 1 from private.support_threads where id=target_thread for update;
 if not found then raise exception 'Thread unavailable';end if;
 if message_text is not null then
  if msg is null or char_length(msg) not between 1 and 2000 then raise exception 'Invalid message';end if;
  insert into private.support_messages(thread_id,sender,body,agent_id) values(target_thread,'support',msg,auth.uid());update private.support_threads set unanswered=false,updated_at=clock_timestamp() where id=target_thread;
 end if;
 return private.support_read(target_thread,after_id);
end;$function$;

CREATE OR REPLACE FUNCTION public.support_inbox(needs_reply boolean, page_number integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'support_agent'::public.app_role then raise exception 'Support only' using errcode='42501';end if;
 if needs_reply is null or page_number is null or page_number<0 or page_number>100000 then raise exception 'Invalid filter';end if;
 return coalesce((select jsonb_agg(r order by r.updated_at desc,r.id) from (select t.id,t.unanswered,t.updated_at,case when t.user_id is null then 'مهمان' else coalesce(nullif(p.full_name,''),'کاربر نووا') end as visitor_name,(select body from private.support_messages m where m.thread_id=t.id order by id desc limit 1) as preview,count(*) over() as total_count from private.support_threads t left join public.profiles p on p.id=t.user_id where t.unanswered=needs_reply order by t.updated_at desc,t.id limit 50 offset page_number*50) r),'[]'::jsonb);
end;$function$;

CREATE OR REPLACE FUNCTION public.support_inbox_topic()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'support_agent'::public.app_role then raise exception 'Support only' using errcode='42501';end if;
 return (select topic from private.support_live_config where id);
end;$function$;

CREATE OR REPLACE FUNCTION public.support_visitor(visitor_token text, after_id bigint DEFAULT 0, message_text text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare t private.support_threads;h text;msg text:=btrim(message_text);uid uuid:=(select auth.uid());
begin
 if visitor_token is null or visitor_token !~ '^[a-f0-9]{64}$' or after_id is null or after_id<0 then raise exception 'Invalid request';end if;
 if message_text is not null and (msg is null or char_length(msg) not between 1 and 2000) then raise exception 'Invalid message';end if;
 h:=encode(sha256(convert_to(visitor_token,'UTF8')),'hex');perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(h,701));
 select * into t from private.support_threads where token_hash=h for update;
 if t.id is null then
  if msg is null then return jsonb_build_object('messages','[]'::jsonb);end if;
  perform pg_catalog.pg_advisory_xact_lock(701,1);
  if (select count(*) from private.support_threads where created_at>now()-interval '1 minute')>=60 then raise exception 'Please try later';end if;
  insert into private.support_threads(token_hash,user_id) values(h,uid) returning * into t;
 end if;
 if t.user_id is not null and t.user_id is distinct from uid then raise exception 'Session changed' using errcode='42501';end if;
 if t.user_id is null and uid is not null then update private.support_threads set user_id=uid where id=t.id;end if;
 if msg is not null then
  if exists(select 1 from private.support_messages where thread_id=t.id and sender='visitor' and created_at>clock_timestamp()-interval '2 seconds') or (select count(*) from private.support_messages where thread_id=t.id and sender='visitor' and created_at>now()-interval '1 hour')>=60 then raise exception 'Please wait before sending';end if;
  insert into private.support_messages(thread_id,sender,body) values(t.id,'visitor',msg);update private.support_threads set unanswered=true,updated_at=clock_timestamp() where id=t.id;
 end if;
 return private.support_read(t.id,after_id);
end;$function$;

CREATE OR REPLACE FUNCTION public.update_floating_exam_progress(target_exam_id uuid, expected_booklet_index integer, target_answers jsonb, advance_booklet boolean DEFAULT false)
 RETURNS TABLE(exam_id uuid, student_id uuid, started_at timestamp with time zone, expires_at timestamp with time zone, current_booklet_index integer, booklet_started_at timestamp with time zone, answers jsonb, updated_at timestamp with time zone, server_now timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare session public.exam_sessions; booklet public.exam_booklets; stamp timestamptz; deadline timestamptz;
 merged jsonb; q integer; choice text; count_booklets integer;
begin
 perform private.assert_floating_exam_student(target_exam_id);
 if jsonb_typeof(target_answers) is distinct from 'object' then raise exception 'Invalid answers format'; end if;
 select * into session from public.exam_sessions s where s.exam_id=target_exam_id and s.student_id=(select auth.uid()) for update;
 stamp:=clock_timestamp();
 if session.exam_id is null or stamp>=session.expires_at then raise exception 'Exam session has expired'; end if;
 if exists(select 1 from public.exam_attempts a where a.exam_id=target_exam_id and a.student_id=(select auth.uid())) then raise exception 'Exam has already been submitted'; end if;
 if expected_booklet_index is distinct from session.current_booklet_index then raise exception 'Booklet state changed'; end if;
 select * into booklet from public.exam_booklets b where b.exam_id=target_exam_id order by b.sort_order offset session.current_booklet_index limit 1;
 if booklet.id is null then raise exception 'Invalid booklet index'; end if;
 deadline:=least(session.expires_at,session.booklet_started_at+booklet.duration_minutes*interval '1 minute');
 merged:=session.answers;
 if stamp<deadline then
 for q in booklet.start_question_number..booklet.end_question_number loop
 merged:=merged-q::text; choice:=target_answers->>q::text;
 if jsonb_typeof(target_answers->q::text)='number' and choice ~ '^[1-4]$' then merged:=merged||jsonb_build_object(q::text,choice::integer); end if;
 end loop;
 elsif not advance_booklet then raise exception 'Booklet time has expired';
 end if;
 if advance_booklet then
 select count(*) into count_booklets from public.exam_booklets b where b.exam_id=target_exam_id;
 if session.current_booklet_index+1>=count_booklets then raise exception 'Use final submission for the last booklet'; end if;
 update public.exam_sessions s set answers=merged,current_booklet_index=s.current_booklet_index+1,
 booklet_started_at=least(stamp,deadline),updated_at=stamp
 where s.exam_id=target_exam_id and s.student_id=(select auth.uid());
 else
 update public.exam_sessions s set answers=merged,updated_at=stamp where s.exam_id=target_exam_id and s.student_id=(select auth.uid());
 end if;
 return query select s.exam_id,s.student_id,s.started_at,s.expires_at,s.current_booklet_index,s.booklet_started_at,s.answers,s.updated_at,clock_timestamp() from public.exam_sessions s where s.exam_id=target_exam_id and s.student_id=(select auth.uid());
end $function$;


-- ===== TRIGGERS =====
CREATE TRIGGER close_pending_renewal_on_service_event AFTER INSERT ON private.student_service_events FOR EACH ROW EXECUTE FUNCTION private.close_pending_renewal_on_service_event();
CREATE TRIGGER consultation_requests_updated_at BEFORE UPDATE ON public.consultation_requests FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER counselor_profiles_updated_at BEFORE UPDATE ON public.counselor_profiles FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER editorial_guard BEFORE INSERT OR DELETE OR UPDATE ON public.konkur_news FOR EACH ROW EXECUTE FUNCTION private.guard_editorial_live();
CREATE TRIGGER editorial_guard BEFORE INSERT OR DELETE OR UPDATE ON public.podcasts FOR EACH ROW EXECUTE FUNCTION private.guard_editorial_live();
CREATE TRIGGER editorial_guard BEFORE INSERT OR DELETE OR UPDATE ON public.resources FOR EACH ROW EXECUTE FUNCTION private.guard_editorial_live();
CREATE TRIGGER enforce_bucket_name_length_trigger BEFORE INSERT OR UPDATE OF name ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_bucket_name_length();
CREATE TRIGGER enforce_versioning_status_transition BEFORE UPDATE OF versioning_status ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_versioning_status_transition();
CREATE TRIGGER exams_lock_started_floating BEFORE UPDATE ON public.exams FOR EACH ROW EXECUTE FUNCTION private.lock_started_floating_exam();
CREATE TRIGGER exams_updated_at BEFORE UPDATE ON public.exams FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER guard_blocked_student_role_change BEFORE UPDATE OF role ON public.profiles FOR EACH ROW EXECUTE FUNCTION private.guard_blocked_student_role_change();
CREATE TRIGGER guard_student_account_block_insert BEFORE INSERT OR UPDATE OF student_id ON private.student_account_blocks FOR EACH ROW EXECUTE FUNCTION private.guard_student_account_block_insert();
CREATE TRIGGER guard_student_login_phone_change BEFORE UPDATE OF phone ON auth.users FOR EACH ROW EXECUTE FUNCTION private.guard_student_login_phone_change();
CREATE TRIGGER guard_student_login_role_change BEFORE UPDATE OF role ON public.profiles FOR EACH ROW EXECUTE FUNCTION private.guard_student_login_role_change();
CREATE TRIGGER guard_student_service_resume BEFORE UPDATE OF registration_status ON public.profiles FOR EACH ROW EXECUTE FUNCTION private.guard_student_service_resume();
CREATE TRIGGER konkur_news_updated_at BEFORE UPDATE ON public.konkur_news FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();
CREATE TRIGGER planner_archive_changed_item_reviews BEFORE DELETE OR UPDATE ON public.weekly_plan_items FOR EACH ROW EXECUTE FUNCTION private.planner_archive_changed_item_reviews();
CREATE TRIGGER planner_archive_changed_topic_reviews BEFORE INSERT OR DELETE OR UPDATE ON private.planner_item_extras FOR EACH ROW EXECUTE FUNCTION private.planner_archive_changed_topic_reviews();
CREATE TRIGGER planner_cancel_removed_source_reviews BEFORE DELETE OR UPDATE ON public.weekly_plan_items FOR EACH ROW EXECUTE FUNCTION private.planner_cancel_removed_source_reviews();
CREATE TRIGGER planner_capture_first_item_tick AFTER INSERT ON public.weekly_plan_item_completions FOR EACH ROW EXECUTE FUNCTION private.planner_capture_first_item_tick();
CREATE TRIGGER planner_forget_changed_item_extras AFTER UPDATE ON public.weekly_plan_items FOR EACH ROW EXECUTE FUNCTION private.planner_forget_changed_item_extras();
CREATE TRIGGER planner_generate_spaced_after_extras AFTER INSERT OR UPDATE ON private.planner_item_extras FOR EACH ROW EXECUTE FUNCTION private.planner_generate_spaced_after_extras();
CREATE TRIGGER planner_generate_spaced_after_tick AFTER INSERT ON private.planner_first_item_ticks FOR EACH ROW EXECUTE FUNCTION private.planner_generate_spaced_after_tick();
CREATE TRIGGER planner_protect_spaced_review_setting BEFORE DELETE OR UPDATE ON private.planner_item_extras FOR EACH ROW EXECUTE FUNCTION private.planner_protect_spaced_review_setting();
CREATE TRIGGER planner_validate_review_setting BEFORE INSERT OR UPDATE ON private.planner_item_extras FOR EACH ROW EXECUTE FUNCTION private.planner_validate_review_setting();
CREATE TRIGGER podcasts_updated_at BEFORE UPDATE ON public.podcasts FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER protect_active_lifecycle_states BEFORE DELETE ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_active_lifecycle_states();
CREATE TRIGGER protect_bucket_control_insert BEFORE INSERT ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_bucket_control_columns('service_role');
CREATE TRIGGER protect_bucket_control_update BEFORE UPDATE OF lifecycle_configuration, lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_bucket_control_columns();
CREATE TRIGGER protect_bucket_control_update_role AFTER UPDATE OF lifecycle_configuration, lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_bucket_lifecycle_service_role('service_role');
CREATE TRIGGER protect_buckets_delete BEFORE DELETE ON storage.buckets FOR EACH STATEMENT EXECUTE FUNCTION storage.protect_delete();
CREATE TRIGGER protect_completed_plan_item BEFORE DELETE OR UPDATE ON public.weekly_plan_items FOR EACH ROW EXECUTE FUNCTION private.protect_completed_plan_item();
CREATE TRIGGER protect_completed_routines BEFORE INSERT OR DELETE OR UPDATE ON public.weekly_plans FOR EACH ROW EXECUTE FUNCTION private.protect_completed_routines();
CREATE TRIGGER protect_counselor_approval BEFORE INSERT OR UPDATE ON public.counselor_profiles FOR EACH ROW EXECUTE FUNCTION private.protect_counselor_approval();
CREATE TRIGGER protect_objects_delete BEFORE DELETE ON storage.objects FOR EACH STATEMENT EXECUTE FUNCTION storage.protect_delete();
CREATE TRIGGER protect_profile_role BEFORE UPDATE OF role ON public.profiles FOR EACH ROW EXECUTE FUNCTION private.protect_profile_role();
CREATE TRIGGER reset_role_after_counselor_delete AFTER DELETE ON public.counselor_profiles FOR EACH ROW EXECUTE FUNCTION private.reset_role_after_counselor_delete();
CREATE TRIGGER resources_updated_at BEFORE UPDATE ON public.resources FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER support_live_notify AFTER INSERT ON private.support_messages FOR EACH ROW EXECUTE FUNCTION private.support_notify();
CREATE TRIGGER sync_counselor_role AFTER UPDATE OF approval_status ON public.counselor_profiles FOR EACH ROW WHEN ((old.approval_status IS DISTINCT FROM new.approval_status)) EXECUTE FUNCTION private.sync_counselor_role();
CREATE TRIGGER update_objects_updated_at BEFORE UPDATE ON storage.objects FOR EACH ROW EXECUTE FUNCTION storage.update_updated_at_column();
CREATE TRIGGER wake_lifecycle_on_policy_write AFTER INSERT OR UPDATE OF lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.wake_lifecycle_state();
CREATE TRIGGER wake_lifecycle_on_versioning_enable AFTER UPDATE OF versioning_status ON storage.buckets FOR EACH ROW WHEN ((new.lifecycle_configuration IS NOT NULL)) EXECUTE FUNCTION storage.wake_lifecycle_state();
CREATE TRIGGER weekly_plan_items_no_new_overlap BEFORE INSERT OR UPDATE OF plan_id, day_of_week ON public.weekly_plan_items FOR EACH ROW EXECUTE FUNCTION private.prevent_plan_item_overlap();
CREATE TRIGGER weekly_plans_no_new_overlap BEFORE INSERT OR UPDATE OF week_start, student_id, status ON public.weekly_plans FOR EACH ROW EXECUTE FUNCTION private.prevent_plan_window_overlap();
CREATE TRIGGER weekly_plans_updated_at BEFORE UPDATE ON public.weekly_plans FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ===== RLS POLICIES (incl. storage) =====
create policy consultation_participants_read on public.consultation_requests as PERMISSIVE for SELECT to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) OR (counselor_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy participants_update_requests on public.consultation_requests as PERMISSIVE for UPDATE to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) OR (counselor_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check (((student_id = ( SELECT auth.uid() AS uid)) OR (counselor_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy students_create_requests on public.consultation_requests as PERMISSIVE for INSERT to authenticated with check (((student_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role)));
create policy submissions_read on public.content_submissions as PERMISSIVE for SELECT to authenticated using (((author_id = ( SELECT auth.uid() AS uid)) OR ((( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role) AND (state <> 'draft'::text))));
create policy admins_delete_counselor_profiles on public.counselor_profiles as PERMISSIVE for DELETE to authenticated using ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role));
create policy admins_insert_counselor_profiles on public.counselor_profiles as PERMISSIVE for INSERT to authenticated with check ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role));
create policy approved_counselors_are_public on public.counselor_profiles as PERMISSIVE for SELECT to anon, authenticated using (((approval_status = 'approved'::approval_status) OR (user_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy counselor_profile_owner_insert on public.counselor_profiles as PERMISSIVE for INSERT to authenticated with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy counselor_profile_owner_update on public.counselor_profiles as PERMISSIVE for UPDATE to authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check (((user_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy assignment_participants_read on public.counselor_students as PERMISSIVE for SELECT to authenticated using (((counselor_id = ( SELECT auth.uid() AS uid)) OR (student_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy participants_read_exam_attempts on public.exam_attempts as PERMISSIVE for SELECT to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((student_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role) AND private.student_services_active(student_id)) OR private.counselor_currently_assigned(student_id)));
create policy eligible_people_read_exam_booklets on public.exam_booklets as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM exams e
  WHERE ((e.id = exam_booklets.exam_id) AND (((e.counselor_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'exam_designer'::app_role)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR private.counselor_can_review_exam(e.id) OR (private.student_can_access_exam(e.id, ( SELECT auth.uid() AS uid)) AND ((e.start_window_ends_at IS NULL) OR (EXISTS ( SELECT 1
           FROM exam_sessions s
          WHERE ((s.exam_id = e.id) AND (s.student_id = ( SELECT auth.uid() AS uid))))))) OR ((( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role) AND private.student_has_submitted_exam(e.id, ( SELECT auth.uid() AS uid))))))));
create policy counselor_reads_student_exam_extensions on public.exam_extensions as PERMISSIVE for SELECT to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND (EXISTS ( SELECT 1
   FROM counselor_students cs
  WHERE ((cs.student_id = exam_extensions.student_id) AND (cs.counselor_id = ( SELECT auth.uid() AS uid)))))));
create policy student_reads_own_exam_extensions on public.exam_extensions as PERMISSIVE for SELECT to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role)));
create policy eligible_people_read_exam_questions on public.exam_questions as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM exams exam
  WHERE ((exam.id = exam_questions.exam_id) AND ((exam.counselor_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((exam.status = 'published'::content_status) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role) AND (now() >= exam.starts_at) AND (now() < (exam.starts_at + make_interval(mins => (exam.duration_minutes)::integer))) AND (EXISTS ( SELECT 1
           FROM counselor_students assignment
          WHERE ((assignment.student_id = ( SELECT auth.uid() AS uid)) AND ((exam.audience = 'all_assigned_students'::exam_audience) OR (assignment.counselor_id = exam.counselor_id)))))))))));
create policy student_reads_own_exam_session on public.exam_sessions as PERMISSIVE for SELECT to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role) AND private.student_services_active(student_id)));
create policy eligible_people_read_exams on public.exams as PERMISSIVE for SELECT to authenticated using ((((counselor_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = ANY (ARRAY['exam_designer'::app_role, 'counselor'::app_role]))) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR private.counselor_can_review_exam(id) OR private.student_can_access_exam(id, ( SELECT auth.uid() AS uid)) OR ((( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role) AND private.student_has_submitted_exam(id, ( SELECT auth.uid() AS uid)))));
create policy approved_authors_delete_news on public.konkur_news as PERMISSIVE for DELETE to authenticated using ((((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_authors_update_news on public.konkur_news as PERMISSIVE for UPDATE to authenticated using ((((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check ((((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_counselors_create_news on public.konkur_news as PERMISSIVE for INSERT to authenticated with check (((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)));
create policy manager_read_archived_news on public.konkur_news as PERMISSIVE for SELECT to authenticated using (((status = 'archived'::content_status) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role)));
create policy news_public_or_owned on public.konkur_news as PERMISSIVE for SELECT to anon, authenticated using (((status = 'published'::content_status) OR (author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_authors_delete_podcasts on public.podcasts as PERMISSIVE for DELETE to authenticated using ((((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_authors_update_podcasts on public.podcasts as PERMISSIVE for UPDATE to authenticated using ((((author_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check ((((author_id = ( SELECT auth.uid() AS uid)) AND (NOT is_sample) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_counselors_create_podcasts on public.podcasts as PERMISSIVE for INSERT to authenticated with check (((author_id = ( SELECT auth.uid() AS uid)) AND (NOT is_sample) AND (( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)));
create policy manager_read_archived_podcasts on public.podcasts as PERMISSIVE for SELECT to authenticated using (((status = 'archived'::content_status) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role)));
create policy podcasts_public_or_owned on public.podcasts as PERMISSIVE for SELECT to anon, authenticated using (((status = 'published'::content_status) OR (author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy profiles_read_own_or_admin on public.profiles as PERMISSIVE for SELECT to authenticated using (((id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy profiles_update_own_or_admin on public.profiles as PERMISSIVE for UPDATE to authenticated using (((id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check (((id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy approved_counselors_create_resources on public.resources as PERMISSIVE for INSERT to authenticated with check (((author_id = ( SELECT auth.uid() AS uid)) AND ( SELECT private.is_approved_counselor() AS is_approved_counselor)));
create policy authors_delete_resources on public.resources as PERMISSIVE for DELETE to authenticated using (((author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy authors_manage_resources on public.resources as PERMISSIVE for UPDATE to authenticated using (((author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))) with check (((author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy manager_read_archived_resources on public.resources as PERMISSIVE for SELECT to authenticated using (((status = 'archived'::content_status) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role)));
create policy published_resources_are_public on public.resources as PERMISSIVE for SELECT to anon, authenticated using (((status = 'published'::content_status) OR (author_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy school_catalog_read on public.school_subjects as PERMISSIVE for SELECT to authenticated using (true);
create policy account_details_owner_or_admin_read on public.student_account_details as PERMISSIVE for SELECT to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy daily_notes_read_current_participants on public.student_daily_notes as PERMISSIVE for SELECT to authenticated using ((((student_id = ( SELECT auth.uid() AS uid)) AND private.student_services_active(student_id)) OR private.counselor_currently_assigned(student_id)));
create policy manual_activations_admin_read on public.student_manual_activations as PERMISSIVE for SELECT to authenticated using ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role));
create policy registration_participants_read on public.student_registrations as PERMISSIVE for SELECT to authenticated using (((student_id = ( SELECT auth.uid() AS uid)) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role)));
create policy assigned_counselor_published_completions on public.weekly_plan_item_completions as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM (weekly_plan_items i
     JOIN weekly_plans p ON ((p.id = i.plan_id)))
  WHERE ((i.id = weekly_plan_item_completions.item_id) AND (p.status = 'published'::content_status) AND private.counselor_currently_assigned(p.student_id)))));
create policy completion_participants_read on public.weekly_plan_item_completions as PERMISSIVE for SELECT to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((student_id = ( SELECT auth.uid() AS uid)) AND private.student_services_active(student_id)) OR (EXISTS ( SELECT 1
   FROM (weekly_plan_items i
     JOIN weekly_plans p ON ((p.id = i.plan_id)))
  WHERE ((i.id = weekly_plan_item_completions.item_id) AND (p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id))))));
create policy assigned_counselor_published_items on public.weekly_plan_items as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND (p.status = 'published'::content_status) AND private.counselor_currently_assigned(p.student_id)))));
create policy counselors_create_plan_items on public.weekly_plan_items as PERMISSIVE for INSERT to authenticated with check ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND (p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id)))));
create policy counselors_delete_plan_items on public.weekly_plan_items as PERMISSIVE for DELETE to authenticated using ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id)))))));
create policy counselors_update_plan_items on public.weekly_plan_items as PERMISSIVE for UPDATE to authenticated using ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id))))))) with check ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id)))))));
create policy plan_participants_read_items on public.weekly_plan_items as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_items.plan_id) AND ((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((p.student_id = ( SELECT auth.uid() AS uid)) AND (p.status = 'published'::content_status) AND private.student_services_active(p.student_id)) OR ((p.counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(p.student_id)))))));
create policy routine_completions_read on public.weekly_plan_routine_completions as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM weekly_plans p
  WHERE ((p.id = weekly_plan_routine_completions.plan_id) AND (p.student_id = weekly_plan_routine_completions.student_id) AND (p.status = 'published'::content_status) AND (((weekly_plan_routine_completions.student_id = ( SELECT auth.uid() AS uid)) AND (( SELECT private.current_user_role() AS current_user_role) = 'student'::app_role)) OR ((( SELECT private.current_user_role() AS current_user_role) = 'counselor'::app_role) AND (EXISTS ( SELECT 1
           FROM counselor_students a
          WHERE ((a.student_id = p.student_id) AND (a.counselor_id = ( SELECT auth.uid() AS uid)))))))))));
create policy assigned_counselor_published_history on public.weekly_plans as PERMISSIVE for SELECT to authenticated using (((status = 'published'::content_status) AND private.counselor_currently_assigned(student_id)));
create policy assigned_counselors_create_plans on public.weekly_plans as PERMISSIVE for INSERT to authenticated with check (((counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(student_id)));
create policy counselors_delete_own_plans on public.weekly_plans as PERMISSIVE for DELETE to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(student_id))));
create policy counselors_update_own_plans on public.weekly_plans as PERMISSIVE for UPDATE to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(student_id)))) with check (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(student_id))));
create policy plan_participants_read on public.weekly_plans as PERMISSIVE for SELECT to authenticated using (((( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) OR ((student_id = ( SELECT auth.uid() AS uid)) AND (status = 'published'::content_status) AND private.student_services_active(student_id)) OR ((counselor_id = ( SELECT auth.uid() AS uid)) AND private.counselor_currently_assigned(student_id))));
create policy biology_cover_read on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'biology-notes-covers'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role)));
create policy biology_manager_delete_unused on storage.objects as PERMISSIVE for DELETE to authenticated using (((bucket_id = ANY (ARRAY['biology-notes-pdf'::text, 'biology-notes-covers'::text])) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) AND ( SELECT private.biology_asset_unused(objects.bucket_id, objects.name) AS biology_asset_unused)));
create policy biology_manager_upload on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = ANY (ARRAY['biology-notes-pdf'::text, 'biology-notes-covers'::text])) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text)));
create policy biology_pdf_read on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'biology-notes-pdf'::text) AND ( SELECT private.biology_can_read_pdf(objects.name) AS biology_can_read_pdf)));
create policy biology_receipt_desk_read on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[2] = 'biology-notes'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role)));
create policy biology_receipt_desk_upload on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[2] = 'biology-notes'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'content_manager'::app_role) AND (name ~ '^[0-9a-f-]{36}/biology-notes/[0-9a-f-]{36}\.(jpg|png|webp)$'::text) AND ( SELECT private.biology_is_student((storage.foldername(objects.name))[1]) AS biology_is_student)));
create policy biology_receipt_protect on storage.objects as RESTRICTIVE for DELETE to authenticated using (((bucket_id <> 'registration-receipts'::text) OR ( SELECT private.biology_receipt_unused(objects.name) AS biology_receipt_unused)));
create policy biology_receipt_upload on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) AND ((storage.foldername(name))[2] = 'biology-notes'::text) AND ( SELECT private.biology_receipt_may_upload() AS biology_receipt_may_upload)));
create policy biology_super_admin_preview on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = ANY (ARRAY['biology-notes-pdf'::text, 'biology-notes-covers'::text])) AND ( SELECT private.biology_super_admin_asset(objects.bucket_id, objects.name) AS biology_super_admin_asset)));
create policy blocked_student_storage on storage.objects as RESTRICTIVE for ALL to authenticated using ((NOT ( SELECT private.is_own_student_account_blocked() AS is_own_student_account_blocked))) with check ((NOT ( SELECT private.is_own_student_account_blocked() AS is_own_student_account_blocked)));
create policy receipt_protect_used_renewal on storage.objects as RESTRICTIVE for DELETE to authenticated using (((bucket_id <> 'registration-receipts'::text) OR ( SELECT private.renewal_receipt_unused(objects.name) AS renewal_receipt_unused)));
create policy receipt_read_participants on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'registration-receipts'::text) AND (((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) OR (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role))));
create policy receipt_remove_unused_admin on storage.objects as PERMISSIVE for DELETE to authenticated using (((bucket_id = 'registration-receipts'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) AND (NOT (EXISTS ( SELECT 1
   FROM student_registrations r
  WHERE (r.receipt_path = objects.name))))));
create policy receipt_remove_unused_own on storage.objects as PERMISSIVE for DELETE to authenticated using (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) AND (NOT (EXISTS ( SELECT 1
   FROM student_registrations r
  WHERE (r.receipt_path = objects.name))))));
create policy receipt_upload_admin_renewal on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) AND (name ~ '^[0-9a-f-]{36}/renewal/[0-9a-f-]{36}\.(jpg|png|webp)$'::text) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE (((p.id)::text = (storage.foldername(objects.name))[1]) AND (p.role = 'student'::app_role) AND (p.registration_status = 'active'::text))))));
create policy receipt_upload_admin_student on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND (( SELECT private.current_user_role() AS current_user_role) = 'admin'::app_role) AND (name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'::text) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE (((p.id)::text = (storage.foldername(objects.name))[1]) AND (p.role = 'student'::app_role) AND (p.registration_status = ANY (ARRAY['incomplete'::text, 'pending'::text])))))));
create policy receipt_upload_own_pending on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) AND ( SELECT course_enrollment_open() AS course_enrollment_open) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'student'::app_role) AND (p.registration_status = ANY (ARRAY['incomplete'::text, 'pending'::text])))))));
create policy receipt_upload_own_renewal on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'registration-receipts'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text) AND ((storage.foldername(name))[2] = 'renewal'::text) AND ( SELECT private.renewal_may_upload() AS renewal_may_upload)));

-- ===== FUNCTION EXECUTE GRANTS (anon/authenticated) =====
grant execute on function admin_activate_student(uuid,uuid,text) to authenticated;
grant execute on function admin_activate_student_auto(uuid,uuid,text) to authenticated;
grant execute on function admin_activate_student_with_course(uuid,uuid,text,text,smallint) to authenticated;
grant execute on function admin_activate_student_without_receipt(uuid,uuid) to authenticated;
grant execute on function admin_assign_student_counselor(uuid,uuid) to authenticated;
grant execute on function admin_change_student_counselor(uuid,uuid,uuid) to authenticated;
grant execute on function admin_change_student_course(uuid,text,smallint,text,smallint) to authenticated;
grant execute on function admin_continue_student_plan_service_review(uuid,integer) to authenticated;
grant execute on function admin_dashboard_counts() to authenticated;
grant execute on function admin_disable_student(uuid,uuid) to authenticated;
grant execute on function admin_list_sheet_export_tokens() to authenticated;
grant execute on function admin_list_student_renewals() to authenticated;
grant execute on function admin_list_super_admins() to authenticated;
grant execute on function admin_list_users() to authenticated;
grant execute on function admin_prepare_password_recovery(uuid) to authenticated;
grant execute on function admin_registration_directory_page(text,text,boolean,integer) to authenticated;
grant execute on function admin_resume_student(uuid,uuid) to authenticated;
grant execute on function admin_resume_student_with_course(uuid,uuid,text,smallint) to authenticated;
grant execute on function admin_review_student_renewal(uuid) to authenticated;
grant execute on function admin_revoke_sheet_export_token(uuid) to authenticated;
grant execute on function admin_set_user_role(uuid,app_role) to authenticated;
grant execute on function admin_student_plan_service_reviews() to authenticated;
grant execute on function admin_submit_student_receipt(uuid,text,text,text) to authenticated;
grant execute on function admin_submit_student_renewal_receipt(uuid,text,text) to authenticated;
grant execute on function admin_user_directory_page(text,integer) to authenticated;
grant execute on function admin_user_directory_page_with_status(text,integer,text) to authenticated;
grant execute on function archive_editorial_content(text,uuid,timestamp with time zone) to authenticated;
grant execute on function begin_floating_exam(uuid) to authenticated;
grant execute on function begin_student_account_block(uuid,boolean,uuid) to authenticated;
grant execute on function biology_admin_orders() to authenticated;
grant execute on function biology_admin_review(uuid,text,text) to authenticated;
grant execute on function biology_apply_code(uuid,text) to authenticated;
grant execute on function biology_desk_archive(uuid,boolean) to authenticated;
grant execute on function biology_desk_grant(uuid,uuid,smallint,text,text) to authenticated;
grant execute on function biology_desk_notes() to authenticated;
grant execute on function biology_desk_orders(text,integer,text) to authenticated;
grant execute on function biology_desk_review(uuid,text,text) to authenticated;
grant execute on function biology_desk_students(text,integer) to authenticated;
grant execute on function biology_manage_list() to authenticated;
grant execute on function biology_order_receipt(uuid) to authenticated;
grant execute on function biology_owned_pdf(uuid) to authenticated;
grant execute on function biology_public_catalog() to anon, authenticated;
grant execute on function biology_reserve(uuid) to authenticated;
grant execute on function biology_save_content(uuid,text,smallint,text,text,boolean) to authenticated;
grant execute on function biology_set_price(uuid,bigint) to authenticated;
grant execute on function biology_set_visibility(uuid,boolean) to authenticated;
grant execute on function biology_staff_preview_path(uuid,text) to authenticated;
grant execute on function biology_student_orders() to authenticated;
grant execute on function biology_submit_receipt(uuid,text,text) to authenticated;
grant execute on function closed_course_fields() to anon, authenticated;
grant execute on function counselor_blocked_student_ids() to authenticated;
grant execute on function counselor_cancel_exam_extension(uuid,uuid) to authenticated;
grant execute on function counselor_completed_plan_item_ids() to authenticated;
grant execute on function counselor_dashboard_summary() to authenticated;
grant execute on function counselor_plan_editor_page(integer,boolean) to authenticated;
grant execute on function counselor_renewal_statuses() to authenticated;
grant execute on function counselor_set_exam_extension(uuid,uuid,timestamp with time zone,timestamp with time zone) to authenticated;
grant execute on function counselor_student_directory() to authenticated;
grant execute on function counselor_student_exam_history(uuid,integer,integer) to authenticated;
grant execute on function counselor_update_student_study(uuid,smallint,study_field) to authenticated;
grant execute on function course_enrollment_open() to authenticated;
grant execute on function designer_archive_topics(text,text) to authenticated;
grant execute on function designer_exam_archive_tags() to authenticated;
grant execute on function designer_exam_attempt_review(uuid,uuid) to authenticated;
grant execute on function designer_exam_attempts(uuid) to authenticated;
grant execute on function designer_exam_box_notes() to authenticated;
grant execute on function designer_exam_boxes() to authenticated;
grant execute on function designer_exam_details(uuid) to authenticated;
grant execute on function edit_content_submission(uuid,jsonb,integer) to authenticated;
grant execute on function editorial_authors() to authenticated;
grant execute on function exam_attempts_for_counselor(uuid) to authenticated;
grant execute on function exam_booklets_for_counselor(uuid) to authenticated;
grant execute on function exam_booklets_for_student_report(uuid) to authenticated;
grant execute on function get_course_offer_settings() to anon, authenticated;
grant execute on function get_course_offer_settings_v2() to anon, authenticated;
grant execute on function get_floating_exam_session(uuid) to authenticated;
grant execute on function list_editorial_live(text,integer) to authenticated;
grant execute on function manage_archived_content(text,uuid,timestamp with time zone,text,jsonb,text) to authenticated;
grant execute on function normalize_weekly_plan_routines(jsonb) to authenticated;
grant execute on function own_account_blocked() to authenticated;
grant execute on function own_dashboard_profile() to authenticated;
grant execute on function performance_debug_enabled() to authenticated;
grant execute on function planner_cancel_spaced_review(uuid) to authenticated;
grant execute on function planner_delete_preset(uuid,text) to authenticated;
grant execute on function planner_delete_topic(uuid,text) to authenticated;
grant execute on function planner_discard_working_draft(uuid,date,text) to authenticated;
grant execute on function planner_editor_available() to authenticated;
grant execute on function planner_get_published_extras(uuid) to authenticated;
grant execute on function planner_get_working_draft(uuid,date) to authenticated;
grant execute on function planner_list_presets(text) to authenticated;
grant execute on function planner_list_topic_chapters(text,text,text,text,text) to authenticated;
grant execute on function planner_list_topics(text,text,text,text,text,text) to authenticated;
grant execute on function planner_publish_working_draft(uuid,date,text) to authenticated;
grant execute on function planner_restore_hidden_topic(uuid,text) to authenticated;
grant execute on function planner_review_today_v2(uuid) to authenticated;
grant execute on function planner_review_week(uuid,date) to authenticated;
grant execute on function planner_save_preset(uuid,text,text,jsonb,boolean,text) to authenticated;
grant execute on function planner_save_topic(uuid,text,text,text,text,text,text,text,text,integer,integer,integer) to authenticated;
grant execute on function planner_save_working_draft_checked(uuid,date,uuid,jsonb,text,timestamp with time zone) to authenticated;
grant execute on function planner_set_historical_review_completed(uuid,boolean) to authenticated;
grant execute on function planner_set_review_completed(uuid,integer,boolean) to authenticated;
grant execute on function planner_set_review_today_v2(uuid,boolean) to authenticated;
grant execute on function planner_set_spaced_review_completed(uuid,boolean) to authenticated;
grant execute on function planner_spaced_reviews_week(uuid,date) to authenticated;
grant execute on function planner_topic_history(uuid,date,integer,text,text,text) to authenticated;
grant execute on function prepare_phone_recovery(text) to anon, authenticated;
grant execute on function private.biology_asset_unused(text,text) to authenticated;
grant execute on function private.biology_can_read_pdf(text) to authenticated;
grant execute on function private.biology_desk_ok() to authenticated;
grant execute on function private.biology_is_student(text) to authenticated;
grant execute on function private.biology_receipt_may_upload() to authenticated;
grant execute on function private.biology_receipt_unused(text) to authenticated;
grant execute on function private.biology_student_ok() to authenticated;
grant execute on function private.biology_super_admin_asset(text,text) to authenticated;
grant execute on function private.counselor_can_review_exam(uuid) to authenticated;
grant execute on function private.current_user_role() to anon, authenticated;
grant execute on function private.is_approved_counselor() to authenticated;
grant execute on function private.is_own_student_account_blocked() to authenticated;
grant execute on function private.is_super_admin() to authenticated;
grant execute on function private.renewal_may_upload() to authenticated;
grant execute on function private.renewal_receipt_unused(text) to authenticated;
grant execute on function private.student_can_access_exam(uuid,uuid) to authenticated;
grant execute on function private.student_has_submitted_exam(uuid,uuid) to authenticated;
grant execute on function published_article_author(uuid) to anon, authenticated;
grant execute on function quote_student_renewal(smallint,text,text,smallint,text) to authenticated;
grant execute on function registration_directory() to authenticated;
grant execute on function reject_blocked_request() to anon, authenticated;
grant execute on function review_content_submission(uuid,text,text,integer) to authenticated;
grant execute on function save_content_submission(text,uuid,jsonb,boolean,integer) to authenticated;
grant execute on function save_designer_archive(uuid,text,text,jsonb,text,text,text) to authenticated;
grant execute on function save_designer_archive(uuid,text,text,jsonb,text,text,text,text,text[],text) to authenticated;
grant execute on function save_designer_exam(uuid,text,text,uuid[],timestamp with time zone,content_status,jsonb,text,timestamp with time zone,uuid[]) to authenticated;
grant execute on function save_student_account_details(jsonb) to authenticated;
grant execute on function save_student_daily_note(date,text) to authenticated;
grant execute on function save_weekly_plan_v2(uuid,uuid,date,text,text,content_status,jsonb) to authenticated;
grant execute on function save_weekly_plan_v3(uuid,uuid,date,text,text,content_status,jsonb) to authenticated;
grant execute on function save_weekly_plan_v4(uuid,uuid,date,text,text,content_status,jsonb) to authenticated;
grant execute on function save_weekly_plan_v5(uuid,uuid,date,text,text,content_status,jsonb,jsonb) to authenticated;
grant execute on function save_weekly_plan_v6(uuid,uuid,date,text,text,content_status,jsonb,jsonb) to authenticated;
grant execute on function save_weekly_plan_v7(uuid,uuid,date,text,text,content_status,jsonb,jsonb) to authenticated;
grant execute on function save_weekly_plan_v8(uuid,uuid,date,text,text,content_status,jsonb,jsonb) to authenticated;
grant execute on function save_weekly_plan_v9(uuid,uuid,date,text,text,content_status,jsonb,jsonb) to authenticated;
grant execute on function search_exam_students(text,integer,integer) to authenticated;
grant execute on function set_designer_exam_explanation(uuid,uuid,text) to authenticated;
grant execute on function set_performance_debug_access(uuid,boolean) to authenticated;
grant execute on function set_updated_at() to anon, authenticated;
grant execute on function set_weekly_plan_item_progress(uuid,boolean,integer) to authenticated;
grant execute on function set_weekly_plan_item_progress(uuid,boolean,integer,integer) to authenticated;
grant execute on function set_weekly_plan_item_progress_with_duration(uuid,boolean,integer,integer) to authenticated;
grant execute on function set_weekly_routine_progress(uuid,integer,integer,text,text,boolean) to authenticated;
grant execute on function set_weekly_routine_progress_v2(uuid,integer,integer,text,text,boolean,integer) to authenticated;
grant execute on function student_box_exam_windows() to authenticated;
grant execute on function student_dashboard_page(integer) to authenticated;
grant execute on function student_exam_extensions() to authenticated;
grant execute on function student_exam_review(uuid) to authenticated;
grant execute on function student_exam_subject_history(uuid,integer) to authenticated;
grant execute on function student_exam_subject_progress(uuid,uuid,integer) to authenticated;
grant execute on function student_renewal_receipt(uuid) to authenticated;
grant execute on function student_renewal_status() to authenticated;
grant execute on function study_budget_catalog(uuid) to authenticated;
grant execute on function study_budget_get(uuid) to authenticated;
grant execute on function study_budget_remove(uuid,uuid) to authenticated;
grant execute on function study_budget_save(uuid,uuid,jsonb) to authenticated;
grant execute on function study_budget_set_chapter(uuid,text,boolean) to authenticated;
grant execute on function submit_booklet_exam(uuid,jsonb) to authenticated;
grant execute on function submit_floating_booklet_exam(uuid,integer,jsonb,boolean) to authenticated;
grant execute on function submit_multiple_choice_exam(uuid,jsonb) to authenticated;
grant execute on function submit_pdf_exam(uuid,text) to authenticated;
grant execute on function submit_student_registration(jsonb) to authenticated;
grant execute on function submit_student_renewal(uuid,text,text) to authenticated;
grant execute on function super_admin_set_course_offer(smallint,text,smallint,integer) to authenticated;
grant execute on function super_admin_set_course_reservation(boolean) to authenticated;
grant execute on function super_admin_set_course_status(text) to authenticated;
grant execute on function superadmin_student_login_lookup(text) to authenticated;
grant execute on function support_agent_thread(uuid,bigint,text) to authenticated;
grant execute on function support_inbox(boolean,integer) to authenticated;
grant execute on function support_inbox_topic() to authenticated;
grant execute on function support_visitor(text,bigint,text) to anon, authenticated;
grant execute on function update_floating_exam_progress(uuid,integer,jsonb,boolean) to authenticated;

-- ===== TABLE GRANTS (anon/authenticated) =====
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE on public.counselor_profiles to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE on public.profiles to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.consultation_requests to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.consultation_requests to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.counselor_profiles to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.counselor_students to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_attempts to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_attempts to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_extensions to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_extensions to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_questions to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exam_questions to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exams to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.exams to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.konkur_news to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.konkur_news to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.podcasts to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.podcasts to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.profiles to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.resources to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.resources to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.school_subjects to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.school_subjects to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plan_item_completions to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plan_item_completions to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plan_items to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plan_items to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plans to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on public.weekly_plans to authenticated;
grant DELETE, INSERT, REFERENCES, TRIGGER, TRUNCATE, UPDATE on public.exam_booklets to anon;
grant DELETE, INSERT, REFERENCES, TRIGGER, TRUNCATE, UPDATE on public.exam_booklets to authenticated;
grant REFERENCES, SELECT, TRIGGER, TRUNCATE on public.content_submissions to anon;
grant REFERENCES, SELECT, TRIGGER, TRUNCATE on public.content_submissions to authenticated;
grant REFERENCES, SELECT, TRIGGER, TRUNCATE on public.counselor_students to authenticated;
grant SELECT on public.exam_sessions to authenticated;
grant SELECT on public.student_account_details to authenticated;
grant SELECT on public.student_daily_notes to authenticated;
grant SELECT on public.student_manual_activations to authenticated;
grant SELECT on public.student_registrations to authenticated;
grant SELECT on public.weekly_plan_routine_completions to authenticated;

-- ===== STORAGE BUCKETS =====
-- bucket biology-notes-covers public=t file_size_limit=5242880 mime={image/jpeg,image/png,image/webp}
-- bucket biology-notes-pdf public=f file_size_limit=52428800 mime={application/pdf}
-- bucket registration-receipts public=f file_size_limit=5242880 mime={image/jpeg,image/png,image/webp}

-- ===== Added 2026-12-16: migration 267_study_timer_sessions (applied to prod) =====
-- Study timer (حالت تمرکز) for the student's daily plan.
--
-- A student starts a timer for one part of today's published plan box, or a
-- free timer on a day without a box. Each start/pause/resume/stop is recorded
-- in private.study_sessions. The timer never ticks a box by itself: the UI
-- suggests the total minutes and the student confirms through the existing
-- set_weekly_plan_item_progress_with_duration RPC.
--
-- Rules (agreed with the owner, 2026-12-16):
--  * one active timer per student (unique partial index), shared by devices;
--  * a running timer closes itself 30 minutes after its planned length
--    ('auto_overtime'); a pause longer than 20 minutes closes it at the pause
--    ('auto_pause'). Closing happens lazily on the next read/start;
--  * a session belongs to the Tehran day it started on;
--  * plan boxes only for today, own published plan, active registration;
--  * read access: the student, the currently assigned counselor, admins.
-- No deletes anywhere. item_id is kept as SET NULL with a label snapshot so a
-- republished plan never removes timer history.

create table private.study_sessions (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete restrict,
  item_id uuid references public.weekly_plan_items(id) on delete set null,
  label text not null,
  study_day date not null,
  planned_minutes smallint not null,
  started_at timestamptz not null default now(),
  paused_at timestamptz,
  paused_seconds integer not null default 0,
  ended_at timestamptz,
  end_reason text,
  created_at timestamptz not null default now(),
  constraint study_sessions_label_check check (char_length(label) between 1 and 160 and label = btrim(label) and label !~ '[[:cntrl:]]'),
  constraint study_sessions_planned_check check (planned_minutes between 5 and 720),
  constraint study_sessions_paused_seconds_check check (paused_seconds >= 0),
  constraint study_sessions_end_check check (ended_at is null or ended_at >= started_at),
  constraint study_sessions_pause_check check (paused_at is null or (ended_at is null and paused_at >= started_at)),
  constraint study_sessions_reason_check check ((ended_at is null and end_reason is null) or (ended_at is not null and end_reason in ('student','auto_overtime','auto_pause')))
);
alter table private.study_sessions enable row level security;
revoke all on table private.study_sessions from public, anon, authenticated;

create unique index study_sessions_one_active_idx on private.study_sessions (student_id) where ended_at is null;
create index study_sessions_student_day_idx on private.study_sessions (student_id, study_day desc);
create index study_sessions_item_idx on private.study_sessions (item_id) where item_id is not null;

-- Seconds actually studied (pauses excluded), at a given moment.
create or replace function private.study_session_seconds(s private.study_sessions, at_time timestamptz)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(0, floor(extract(epoch from (coalesce(s.ended_at, coalesce(s.paused_at, at_time)) - s.started_at)))::integer - s.paused_seconds);
$$;

-- Lazily closes the caller's stale active session (see rules above).
create or replace function private.study_timer_close_stale(target_student_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare s private.study_sessions%rowtype; cap timestamptz;
begin
  select * into s from private.study_sessions where student_id = target_student_id and ended_at is null for update;
  if s.id is null then return; end if;
  if s.paused_at is not null then
    if now() - s.paused_at > interval '20 minutes' then
      update private.study_sessions set ended_at = s.paused_at, paused_at = null, end_reason = 'auto_pause' where id = s.id;
    end if;
    return;
  end if;
  cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);
  if now() > cap then
    update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
  end if;
end; $$;

create or replace function private.study_session_json(s private.study_sessions)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', s.id, 'item_id', s.item_id, 'label', s.label, 'study_day', s.study_day,
    'planned_minutes', s.planned_minutes, 'started_at', s.started_at, 'paused_at', s.paused_at,
    'paused_seconds', s.paused_seconds, 'ended_at', s.ended_at, 'end_reason', s.end_reason,
    'studied_seconds', private.study_session_seconds(s, now()), 'server_now', now());
$$;

create or replace function private.require_active_student()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare me uuid := (select auth.uid());
begin
  if me is null or (select private.current_user_role()) is distinct from 'student'::public.app_role
     or not exists (select 1 from public.profiles p where p.id = me and p.registration_status = 'active') then
    raise exception 'Only active students can use the study timer' using errcode = '42501';
  end if;
  return me;
end; $$;

-- Today's sessions of the caller (closes a stale one first).
create or replace function public.study_timer_today()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); today date := timezone('Asia/Tehran', now())::date;
begin
  perform private.study_timer_close_stale(me);
  return jsonb_build_object(
    'today', today, 'server_now', now(),
    'sessions', coalesce((select jsonb_agg(private.study_session_json(s) order by s.started_at)
      from private.study_sessions s where s.student_id = me and (s.study_day = today or s.ended_at is null)), '[]'::jsonb));
end; $$;

create or replace function public.study_timer_start(target_item_id uuid, target_label text, target_planned_minutes integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_active_student();
  today date := timezone('Asia/Tehran', now())::date;
  clean_label text := btrim(coalesce(target_label, ''));
  item_subject text;
  created private.study_sessions%rowtype;
begin
  if target_planned_minutes is null or target_planned_minutes not between 5 and 720 then
    raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));
  if target_item_id is not null then
    select item.subject into item_subject
    from public.weekly_plan_items item
    join public.weekly_plans plan on plan.id = item.plan_id
    where item.id = target_item_id and plan.student_id = me and plan.status = 'published'
      and plan.week_start + item.day_of_week = today;
    if item_subject is null then
      raise exception 'Only own published boxes of today can be timed' using errcode = '42501';
    end if;
    if clean_label = '' then clean_label := item_subject; end if;
  end if;
  if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
    raise exception 'Invalid timer label' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  if exists (select 1 from private.study_sessions where student_id = me and ended_at is null) then
    raise exception 'Another timer is already running' using errcode = '55006';
  end if;
  insert into private.study_sessions (student_id, item_id, label, study_day, planned_minutes)
  values (me, target_item_id, clean_label, today, target_planned_minutes::smallint)
  returning * into created;
  return private.study_session_json(created);
end; $$;

create or replace function public.study_timer_pause(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions set paused_at = now()
  where id = target_session_id and student_id = me and ended_at is null and paused_at is null
  returning * into s;
  if s.id is null then raise exception 'Timer is not running' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

create or replace function public.study_timer_resume(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (now() - paused_at)))::integer), paused_at = null
  where id = target_session_id and student_id = me and ended_at is null and paused_at is not null
  returning * into s;
  if s.id is null then raise exception 'Timer is not paused' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

create or replace function public.study_timer_stop(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set ended_at = coalesce(paused_at, now()), paused_at = null, end_reason = 'student'
  where id = target_session_id and student_id = me and ended_at is null
  returning * into s;
  if s.id is null then
    -- Already closed (for example automatically): return it unchanged.
    select * into s from private.study_sessions where id = target_session_id and student_id = me;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
  end if;
  return private.study_session_json(s);
end; $$;

-- Timer minutes per plan box, for the student and the counselor report.
create or replace function public.study_timer_item_totals(target_student_id uuid)
returns table(item_id uuid, timer_seconds integer, sessions integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (
    ((select auth.uid()) = target_student_id and (select private.current_user_role()) = 'student'::public.app_role)
    or private.counselor_currently_assigned(target_student_id)
    or (select private.current_user_role()) = 'admin'::public.app_role
  ) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select s.item_id, sum(private.study_session_seconds(s, now()))::integer, count(*)::integer
    from private.study_sessions s
    where s.student_id = target_student_id and s.item_id is not null
    group by s.item_id;
end; $$;

revoke all on function private.study_session_seconds(private.study_sessions, timestamptz) from public, anon, authenticated;
revoke all on function private.study_timer_close_stale(uuid) from public, anon, authenticated;
revoke all on function private.study_session_json(private.study_sessions) from public, anon, authenticated;
revoke all on function private.require_active_student() from public, anon, authenticated;
revoke all on function public.study_timer_today() from public, anon;
revoke all on function public.study_timer_start(uuid, text, integer) from public, anon;
revoke all on function public.study_timer_pause(uuid) from public, anon;
revoke all on function public.study_timer_resume(uuid) from public, anon;
revoke all on function public.study_timer_stop(uuid) from public, anon;
revoke all on function public.study_timer_item_totals(uuid) from public, anon;
grant execute on function public.study_timer_today() to authenticated;
grant execute on function public.study_timer_start(uuid, text, integer) to authenticated;
grant execute on function public.study_timer_pause(uuid) to authenticated;
grant execute on function public.study_timer_resume(uuid) to authenticated;
grant execute on function public.study_timer_stop(uuid) to authenticated;
grant execute on function public.study_timer_item_totals(uuid) to authenticated;

-- ===== Added 2026-12-16: migration 268_always_active_students (applied to prod) =====
-- 268: students the owner keeps always active (test/owner accounts).
-- A listed student can never leave registration_status = 'active'
-- (admin_disable_student and any other update are blocked). Rows are added by the owner via SQL only.
create table if not exists private.always_active_students (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  note text,
  created_at timestamptz not null default now()
);
alter table private.always_active_students enable row level security;
revoke all on private.always_active_students from public, anon, authenticated;

create or replace function private.guard_always_active_student()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.registration_status is distinct from 'active'
     and exists (select 1 from private.always_active_students a where a.student_id = old.id) then
    raise exception 'This student is locked as always active' using errcode = '42501';
  end if;
  return new;
end; $$;
revoke all on function private.guard_always_active_student() from public, anon, authenticated;

drop trigger if exists guard_always_active_student on public.profiles;
create trigger guard_always_active_student
  before update of registration_status on public.profiles
  for each row execute function private.guard_always_active_student();

insert into private.always_active_students(student_id, note)
values ('6bdd30c6-1e52-4fba-a496-5b6a5a88a7c0', 'Owner test account (doob0508), locked 2026-12-16')
on conflict (student_id) do nothing;

-- ===== Migration 269 (study timer presence detection), applied 2026-12-16 =====
-- 269: presence detection for the study timer (phase 2).
--
-- Detection runs only in the student's browser (camera, on-device model); no
-- image or video ever leaves the device. When nobody is at the desk for a
-- moment, the client calls study_timer_presence_pause with how long
-- the desk has been empty, so those seconds are not counted as study. When the
-- student comes back the client resumes with the normal study_timer_resume,
-- but only for a pause that presence made (paused_by = 'presence').
-- Existing auto-stop rules still apply (a pause over 20 minutes closes the
-- session at its pause start).

alter table private.study_sessions
  add column paused_by text,
  add column resumed_at timestamptz;
update private.study_sessions set paused_by = 'student' where paused_at is not null;
alter table private.study_sessions
  add constraint study_sessions_paused_by_check check ((paused_at is null and paused_by is null) or (paused_at is not null and paused_by in ('student','presence')));

create or replace function private.study_session_json(s private.study_sessions)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', s.id, 'item_id', s.item_id, 'label', s.label, 'study_day', s.study_day,
    'planned_minutes', s.planned_minutes, 'started_at', s.started_at, 'paused_at', s.paused_at,
    'paused_seconds', s.paused_seconds, 'ended_at', s.ended_at, 'end_reason', s.end_reason,
    'paused_by', s.paused_by,
    'studied_seconds', private.study_session_seconds(s, now()), 'server_now', now());
$$;

-- A stale pause closes the session; clear paused_by with paused_at.
create or replace function private.study_timer_close_stale(target_student_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare s private.study_sessions%rowtype; cap timestamptz;
begin
  select * into s from private.study_sessions where student_id = target_student_id and ended_at is null for update;
  if s.id is null then return; end if;
  if s.paused_at is not null then
    if now() - s.paused_at > interval '20 minutes' then
      update private.study_sessions
      set ended_at = s.paused_at, paused_at = null, paused_by = null, end_reason = 'auto_pause'
      where id = s.id;
    end if;
    return;
  end if;
  cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);
  if now() > cap then
    update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
  end if;
end; $$;

create or replace function public.study_timer_pause(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions set paused_at = now(), paused_by = 'student'
  where id = target_session_id and student_id = me and ended_at is null and paused_at is null
  returning * into s;
  if s.id is null then raise exception 'Timer is not running' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

create or replace function public.study_timer_resume(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (now() - paused_at)))::integer),
      paused_at = null, paused_by = null, resumed_at = now()
  where id = target_session_id and student_id = me and ended_at is null and paused_at is not null
  returning * into s;
  if s.id is null then raise exception 'Timer is not paused' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

-- Pause because the desk is empty. away_seconds (0..10) back-dates the pause,
-- never before the session start or the last resume, so nothing is counted twice.
create or replace function public.study_timer_presence_pause(target_session_id uuid, away_seconds integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  if away_seconds is null or away_seconds < 0 or away_seconds > 10 then
    raise exception 'away_seconds must be between 0 and 10' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set paused_at = greatest(started_at, coalesce(resumed_at, started_at), now() - make_interval(secs => away_seconds)),
      paused_by = 'presence'
  where id = target_session_id and student_id = me and ended_at is null and paused_at is null
  returning * into s;
  if s.id is null then raise exception 'Timer is not running' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

revoke all on function public.study_timer_presence_pause(uuid, integer) from public, anon;
grant execute on function public.study_timer_presence_pause(uuid, integer) to authenticated;
revoke all on function private.study_session_json(private.study_sessions) from public, anon, authenticated;
revoke all on function private.study_timer_close_stale(uuid) from public, anon, authenticated;

-- ===== Migration 270 (study_timer_stop clears paused_by), applied 2026-12-17 =====
-- 270: End Part while paused failed: 269 added paused_by with a check that it
-- is null whenever paused_at is null, but study_timer_stop cleared only paused_at.
create or replace function public.study_timer_stop(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set ended_at = coalesce(paused_at, now()), paused_at = null, paused_by = null, end_reason = 'student'
  where id = target_session_id and student_id = me and ended_at is null
  returning * into s;
  if s.id is null then
    -- Already closed (for example automatically): return it unchanged.
    select * into s from private.study_sessions where id = target_session_id and student_id = me;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
  end if;
  return private.study_session_json(s);
end; $$;

-- ===== Migration 271 (auto weekly plans for test students), applied 2026-12-17 =====
-- 271: automatic weekly plans for owner test students.
-- A listed student always has a published plan covering the next 7 days
-- (Tehran time), with at least 4 boxes on every day. Checked daily by pg_cron;
-- a new 7-day plan is created only when the current one is about to end.
create extension if not exists pg_cron with schema pg_catalog;

create table if not exists private.auto_plan_students (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  counselor_id uuid not null references public.profiles(id) on delete restrict,
  note text,
  created_at timestamptz not null default now()
);
alter table private.auto_plan_students enable row level security;
revoke all on private.auto_plan_students from public, anon, authenticated;

create or replace function private.auto_weekly_plans_run()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s record;
  today date := (now() at time zone 'Asia/Tehran')::date;
  covered date;
  start_day date;
  new_plan uuid;
  made integer := 0;
  d integer;
  b integer;
  subj text[] := array['ریاضی ۱','فیزیک ۱','شیمی ۱','هندسه ۱','ادبیات فارسی ۱','عربی ۱','زبان انگلیسی ۱'];
  acts public.study_activity_type[] := array['lesson','practice_tests','review','homework']::public.study_activity_type[];
  mins smallint[] := array[90,60,60,45]::smallint[];
begin
  for s in select * from private.auto_plan_students loop
    select max(p.week_start + coalesce((select max(i.day_of_week) from public.weekly_plan_items i where i.plan_id = p.id), 6))
      into covered
      from public.weekly_plans p
     where p.student_id = s.student_id and p.status in ('draft','published');
    if covered is not null and covered >= today + 1 then continue; end if;
    start_day := greatest(today, coalesce(covered + 1, today));
    if exists (select 1 from public.weekly_plans p where p.student_id = s.student_id and p.week_start = start_day) then continue; end if;

    insert into public.weekly_plans(counselor_id, student_id, week_start, title, status)
    values (s.counselor_id, s.student_id, start_day, 'برنامه هفتگی', 'published')
    returning id into new_plan;

    for d in 0..6 loop
      for b in 1..4 loop
        insert into public.weekly_plan_items(plan_id, day_of_week, duration_minutes, subject, activity_type, sort_order)
        values (new_plan, d, mins[b], subj[1 + ((d + b - 1) % array_length(subj, 1))], acts[b], b - 1);
      end loop;
    end loop;
    made := made + 1;
  end loop;
  return made;
end; $$;
revoke all on function private.auto_weekly_plans_run() from public, anon, authenticated;

-- 00:05 Tehran = 20:35 UTC (Iran has no DST).
select cron.unschedule(jobid) from cron.job where jobname = 'nova-auto-weekly-plans';
select cron.schedule('nova-auto-weekly-plans', '35 20 * * *', 'select private.auto_weekly_plans_run()');

-- 272_study_timer_sync (applied 2026-12-18)
-- 272: offline-first study timer (owner, 2026-12-18).
--
-- The timer runs in the student's browser and keeps working without a
-- connection. Every action (start, pause, presence pause, resume, stop) is
-- queued on the device with the time it happened and sent later in order via
-- study_timer_sync. The browser never sends video or anything else: only these
-- timer events.
--
-- Times come from the device, so the server never trusts them blindly: each
-- event time is clamped to [the session's last change, now()] and to at most
-- 12 hours ago. Changing the phone clock cannot move time into the future or
-- before an earlier event. Replays are harmless: a start with an existing id,
-- a pause of a paused session, a resume of a running one or a stop of a closed
-- one is skipped. The auto-stop rules are kept (planned + 30 min overtime;
-- a pause over 20 minutes closes the session at the pause start).
-- The old per-action functions stay for pages still open on the old code.

create or replace function private.study_timer_clamp(s private.study_sessions, at_time timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select greatest(
    s.started_at, coalesce(s.resumed_at, s.started_at), coalesce(s.paused_at, s.started_at),
    now() - interval '12 hours',
    least(now(), coalesce(at_time, now())));
$$;

create or replace function public.study_timer_sync(events jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_active_student();
  e jsonb;
  kind text;
  sid uuid;
  at_time timestamptz;
  s private.study_sessions%rowtype;
  other private.study_sessions%rowtype;
  item_subject text;
  clean_label text;
  planned integer;
  day date;
  cap timestamptz;
begin
  if events is null or jsonb_typeof(events) <> 'array' or jsonb_array_length(events) > 100 then
    raise exception 'events must be an array of at most 100 items' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));

  for e in select value from jsonb_array_elements(events) loop
    kind := e->>'kind';
    begin
      sid := (e->>'session_id')::uuid;
      at_time := (e->>'at')::timestamptz;
    exception when others then
      raise exception 'Invalid timer event' using errcode = '22023';
    end;
    if sid is null or kind is null then raise exception 'Invalid timer event' using errcode = '22023'; end if;
    at_time := least(now(), greatest(now() - interval '12 hours', coalesce(at_time, now())));

    if kind = 'start' then
      if exists (select 1 from private.study_sessions where id = sid) then
        if not exists (select 1 from private.study_sessions where id = sid and student_id = me) then
          raise exception 'Timer not found' using errcode = '42501';
        end if;
        continue; -- replayed start
      end if;
      planned := nullif(e->>'planned_minutes', '')::integer;
      if planned is null or planned not between 5 and 720 then
        raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
      end if;
      clean_label := btrim(coalesce(e->>'label', ''));
      day := timezone('Asia/Tehran', at_time)::date;
      if nullif(e->>'item_id', '') is not null then
        select item.subject into item_subject
        from public.weekly_plan_items item
        join public.weekly_plans plan on plan.id = item.plan_id
        where item.id = (e->>'item_id')::uuid and plan.student_id = me and plan.status = 'published'
          and plan.week_start + item.day_of_week = day;
        if item_subject is null then
          raise exception 'Only own published boxes of today can be timed' using errcode = '42501';
        end if;
        if clean_label = '' then clean_label := item_subject; end if;
      end if;
      if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
        raise exception 'Invalid timer label' using errcode = '22023';
      end if;
      -- One timer at a time: an older open timer (another device) ends where this one starts.
      select * into other from private.study_sessions where student_id = me and ended_at is null for update;
      if other.id is not null then
        update private.study_sessions
        set ended_at = coalesce(paused_at, greatest(started_at, coalesce(resumed_at, started_at), at_time)),
            paused_at = null, paused_by = null, end_reason = 'student'
        where id = other.id;
      end if;
      insert into private.study_sessions (id, student_id, item_id, label, study_day, planned_minutes, started_at)
      values (sid, me, nullif(e->>'item_id', '')::uuid, clean_label, day, planned::smallint, at_time);
      continue;
    end if;

    select * into s from private.study_sessions where id = sid and student_id = me for update;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
    if s.ended_at is not null then continue; end if; -- already closed (replay or auto-stop)
    at_time := private.study_timer_clamp(s, at_time);
    cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);

    if kind in ('pause', 'presence_pause') then
      if s.paused_at is not null then continue; end if;
      if at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions
        set paused_at = at_time, paused_by = case when kind = 'pause' then 'student' else 'presence' end
        where id = s.id;
      end if;
    elsif kind = 'resume' then
      if s.paused_at is null then continue; end if;
      if at_time - s.paused_at > interval '20 minutes' then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null, end_reason = 'auto_pause'
        where id = s.id;
      else
        update private.study_sessions
        set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (at_time - paused_at)))::integer),
            paused_at = null, paused_by = null, resumed_at = at_time
        where id = s.id;
      end if;
    elsif kind = 'stop' then
      if s.paused_at is not null then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null,
            end_reason = case when at_time - s.paused_at > interval '20 minutes' then 'auto_pause' else 'student' end
        where id = s.id;
      elsif at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions set ended_at = at_time, end_reason = 'student' where id = s.id;
      end if;
    else
      raise exception 'Invalid timer event' using errcode = '22023';
    end if;
  end loop;

  return public.study_timer_today();
end; $$;

revoke all on function private.study_timer_clamp(private.study_sessions, timestamptz) from public, anon, authenticated;
revoke all on function public.study_timer_sync(jsonb) from public, anon;
grant execute on function public.study_timer_sync(jsonb) to authenticated;

-- 273_counselor_student_exam_pdfs (applied 2026-12-21)
-- 273: exam PDFs for counselors before the exam (owner + Yas, 2026-12-21).
--
-- Students ask for the question booklet PDF before their exam so they can
-- print it. The counselor now gets it from /dashboard/counselor/exam-pdfs
-- instead of a chain of messages.
--
-- Only the question PDF (pdf_url) is returned: never explanation_pdf_url,
-- key_answers or subject_ranges. Only for a student assigned to the calling
-- counselor, only published booklet exams that student can take, only exams
-- the student has not submitted, and only when the student's own window
-- (counselor extension, then the planner exam box, then the exam itself)
-- starts within the next 7 days or is open right now.

create or replace function public.counselor_student_exam_pdfs(target_student_id uuid)
returns table(
  exam_id uuid, title text, starts_at timestamptz, ends_at timestamptz,
  booklet_id uuid, booklet_title text, question_count integer,
  sort_order integer, pdf_url text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists (
       select 1 from public.counselor_students cs
       where cs.student_id = target_student_id and cs.counselor_id = (select auth.uid())
     )
  then raise exception 'Student not assigned' using errcode = '42501'; end if;

  return query
  with win as (
    select exam.id, exam.title,
      coalesce(ext.starts_at, box.starts_at, exam.starts_at) as w_start,
      coalesce(ext.ends_at, box.ends_at, exam.start_window_ends_at,
               exam.starts_at + make_interval(mins => exam.duration_minutes::integer)) as w_end
    from public.exams exam
    left join lateral private.box_exam_window(exam.id, target_student_id) box on true
    left join public.exam_extensions ext
      on ext.exam_id = exam.id and ext.student_id = target_student_id
    where exam.status = 'published' and exam.mode = 'booklet'
      and private.student_can_access_exam(exam.id, target_student_id)
      and not exists (
        select 1 from public.exam_attempts a
        where a.exam_id = exam.id and a.student_id = target_student_id
          and a.submitted_at is not null
      )
  )
  select win.id, win.title, win.w_start, win.w_end,
         b.id, b.title, b.question_count::integer, b.sort_order::integer, b.pdf_url
  from win
  join public.exam_booklets b on b.exam_id = win.id
  where win.w_start <= now() + interval '7 days'
    and win.w_end > now()
    and nullif(btrim(b.pdf_url), '') is not null
  order by win.w_start, win.id, b.sort_order
  limit 200;
end $$;

revoke all on function public.counselor_student_exam_pdfs(uuid) from public, anon;
grant execute on function public.counselor_student_exam_pdfs(uuid) to authenticated;

-- 274_study_timer_other_days (applied 2026-12-21)
-- 274: time boxes from other days (owner + Yas, 2026-12-21).
--
-- Students may run the focus timer (and presence camera) on their own
-- published boxes from 7 days back to 7 days ahead, not only today's. The
-- session's study_day stays the day the timer actually ran.
-- A box of a coming day (up to 7 days ahead) can be ticked done early only
-- when the student has already timed it; past boxes work as before.
-- Bodies are the live definitions with only these conditions changed.

CREATE OR REPLACE FUNCTION public.study_timer_start(target_item_id uuid, target_label text, target_planned_minutes integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.require_active_student();
  today date := timezone('Asia/Tehran', now())::date;
  clean_label text := btrim(coalesce(target_label, ''));
  item_subject text;
  created private.study_sessions%rowtype;
begin
  if target_planned_minutes is null or target_planned_minutes not between 5 and 720 then
    raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));
  if target_item_id is not null then
    select item.subject into item_subject
    from public.weekly_plan_items item
    join public.weekly_plans plan on plan.id = item.plan_id
    where item.id = target_item_id and plan.student_id = me and plan.status = 'published'
      and plan.week_start + item.day_of_week between today - 7 and today + 7;
    if item_subject is null then
      raise exception 'Only own published boxes from 7 days back to 7 days ahead can be timed' using errcode = '42501';
    end if;
    if clean_label = '' then clean_label := item_subject; end if;
  end if;
  if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
    raise exception 'Invalid timer label' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  if exists (select 1 from private.study_sessions where student_id = me and ended_at is null) then
    raise exception 'Another timer is already running' using errcode = '55006';
  end if;
  insert into private.study_sessions (student_id, item_id, label, study_day, planned_minutes)
  values (me, target_item_id, clean_label, today, target_planned_minutes::smallint)
  returning * into created;
  return private.study_session_json(created);
end; $function$;

CREATE OR REPLACE FUNCTION public.study_timer_sync(events jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.require_active_student();
  e jsonb;
  kind text;
  sid uuid;
  at_time timestamptz;
  s private.study_sessions%rowtype;
  other private.study_sessions%rowtype;
  item_subject text;
  clean_label text;
  planned integer;
  day date;
  cap timestamptz;
begin
  if events is null or jsonb_typeof(events) <> 'array' or jsonb_array_length(events) > 100 then
    raise exception 'events must be an array of at most 100 items' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));

  for e in select value from jsonb_array_elements(events) loop
    kind := e->>'kind';
    begin
      sid := (e->>'session_id')::uuid;
      at_time := (e->>'at')::timestamptz;
    exception when others then
      raise exception 'Invalid timer event' using errcode = '22023';
    end;
    if sid is null or kind is null then raise exception 'Invalid timer event' using errcode = '22023'; end if;
    at_time := least(now(), greatest(now() - interval '12 hours', coalesce(at_time, now())));

    if kind = 'start' then
      if exists (select 1 from private.study_sessions where id = sid) then
        if not exists (select 1 from private.study_sessions where id = sid and student_id = me) then
          raise exception 'Timer not found' using errcode = '42501';
        end if;
        continue; -- replayed start
      end if;
      planned := nullif(e->>'planned_minutes', '')::integer;
      if planned is null or planned not between 5 and 720 then
        raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
      end if;
      clean_label := btrim(coalesce(e->>'label', ''));
      day := timezone('Asia/Tehran', at_time)::date;
      if nullif(e->>'item_id', '') is not null then
        select item.subject into item_subject
        from public.weekly_plan_items item
        join public.weekly_plans plan on plan.id = item.plan_id
        where item.id = (e->>'item_id')::uuid and plan.student_id = me and plan.status = 'published'
          and plan.week_start + item.day_of_week between day - 7 and day + 7;
        if item_subject is null then
          raise exception 'Only own published boxes from 7 days back to 7 days ahead can be timed' using errcode = '42501';
        end if;
        if clean_label = '' then clean_label := item_subject; end if;
      end if;
      if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
        raise exception 'Invalid timer label' using errcode = '22023';
      end if;
      -- One timer at a time: an older open timer (another device) ends where this one starts.
      select * into other from private.study_sessions where student_id = me and ended_at is null for update;
      if other.id is not null then
        update private.study_sessions
        set ended_at = coalesce(paused_at, greatest(started_at, coalesce(resumed_at, started_at), at_time)),
            paused_at = null, paused_by = null, end_reason = 'student'
        where id = other.id;
      end if;
      insert into private.study_sessions (id, student_id, item_id, label, study_day, planned_minutes, started_at)
      values (sid, me, nullif(e->>'item_id', '')::uuid, clean_label, day, planned::smallint, at_time);
      continue;
    end if;

    select * into s from private.study_sessions where id = sid and student_id = me for update;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
    if s.ended_at is not null then continue; end if; -- already closed (replay or auto-stop)
    at_time := private.study_timer_clamp(s, at_time);
    cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);

    if kind in ('pause', 'presence_pause') then
      if s.paused_at is not null then continue; end if;
      if at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions
        set paused_at = at_time, paused_by = case when kind = 'pause' then 'student' else 'presence' end
        where id = s.id;
      end if;
    elsif kind = 'resume' then
      if s.paused_at is null then continue; end if;
      if at_time - s.paused_at > interval '20 minutes' then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null, end_reason = 'auto_pause'
        where id = s.id;
      else
        update private.study_sessions
        set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (at_time - paused_at)))::integer),
            paused_at = null, paused_by = null, resumed_at = at_time
        where id = s.id;
      end if;
    elsif kind = 'stop' then
      if s.paused_at is not null then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null,
            end_reason = case when at_time - s.paused_at > interval '20 minutes' then 'auto_pause' else 'student' end
        where id = s.id;
      elsif at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions set ended_at = at_time, end_reason = 'student' where id = s.id;
      end if;
    else
      raise exception 'Invalid timer event' using errcode = '22023';
    end if;
  end loop;

  return public.study_timer_today();
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer, target_completed_minutes integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if target_completed is null then raise exception 'Completion state is required'; end if;
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can update plan progress';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type into target_student_id, target_activity
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and (plan.week_start + item.day_of_week <= tehran_today
         or (plan.week_start + item.day_of_week <= tehran_today + 7
             and exists(select 1 from private.study_sessions s
                        where s.item_id = item.id and s.student_id = (select auth.uid()))));
  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if not target_completed and (target_completed_test_count is not null or target_completed_minutes is not null) then
    raise exception 'Clear values when removing progress';
  end if;
  if target_activity = 'practice_tests'::public.study_activity_type then
    if target_completed_minutes is not null then raise exception 'Test boxes accept only a test count'; end if;
    if target_completed_test_count is not null and target_completed_test_count not between 1 and 5000 then
      raise exception 'Test count must be between 1 and 5000';
    end if;
  else
    if target_completed_test_count is not null then raise exception 'Test count is only supported for test activities'; end if;
    if target_completed_minutes is not null and target_completed_minutes not between 1 and 1440 then
      raise exception 'Study minutes must be between 1 and 1440';
    end if;
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions
      (item_id,student_id,completed_at,checked_at,completed_test_count,completed_minutes)
    values (target_item_id,target_student_id,now(),now(),target_completed_test_count::smallint,target_completed_minutes::smallint)
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count,
      completed_minutes = case when target_activity = 'practice_tests'::public.study_activity_type and weekly_plan_item_completions.test_duration_recorded then weekly_plan_item_completions.completed_minutes else excluded.completed_minutes end;
      -- checked_at deliberately retains the first tick time on edits.
  else
    delete from public.weekly_plan_item_completions
    where item_id=target_item_id and student_id=target_student_id;
  end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  target_test_goal smallint;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if (select private.current_user_role())
    is distinct from 'student'::public.app_role
  then
    raise exception 'Only students can update plan progress';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type, item.target_test_count
  into target_student_id, target_activity, target_test_goal
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and (plan.week_start + item.day_of_week <= tehran_today
         or (plan.week_start + item.day_of_week <= tehran_today + 7
             and exists(select 1 from private.study_sessions s
                        where s.item_id = item.id and s.student_id = (select auth.uid()))));

  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if target_activity = 'practice_tests'::public.study_activity_type
    and target_completed
    and (
      target_test_goal is null
      or target_completed_test_count is null
      or target_completed_test_count not between 1 and 5000
    )
  then
    raise exception 'Completed test count is required';
  end if;

  if target_activity <> 'practice_tests'::public.study_activity_type
    and target_completed_test_count is not null
  then
    raise exception 'Test count is only supported for test activities';
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions (
      item_id,
      student_id,
      completed_at,
      checked_at,
      completed_test_count
    )
    values (
      target_item_id,
      target_student_id,
      now(),
      now(),
      case
        when target_activity = 'practice_tests'::public.study_activity_type
          then target_completed_test_count::smallint
        else null
      end
    )
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count;
      -- checked_at is deliberately not updated: the first tick stays auditable.
  else
    delete from public.weekly_plan_item_completions
    where item_id = target_item_id
      and student_id = target_student_id;
  end if;
end;
$function$;
