-- GymGen schema for Neon Postgres. Times are stored in UTC (timestamptz);
-- "which day / week" is always worked out in Asia/Kolkata.

-- Better Auth tables (names and columns as Better Auth expects).
create table "user" (
  id text primary key,
  name text not null,
  email text not null unique,
  "emailVerified" boolean not null default false,
  image text,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz not null default now()
);
create table session (
  id text primary key,
  "expiresAt" timestamptz not null,
  token text not null unique,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz not null default now(),
  "ipAddress" text,
  "userAgent" text,
  "userId" text not null references "user"(id) on delete cascade
);
create table account (
  id text primary key,
  "accountId" text not null,
  "providerId" text not null,
  "userId" text not null references "user"(id) on delete cascade,
  "accessToken" text,
  "refreshToken" text,
  "idToken" text,
  "accessTokenExpiresAt" timestamptz,
  "refreshTokenExpiresAt" timestamptz,
  scope text,
  password text,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz not null default now()
);
create table verification (
  id text primary key,
  identifier text not null,
  value text not null,
  "expiresAt" timestamptz not null,
  "createdAt" timestamptz not null default now(),
  "updatedAt" timestamptz not null default now()
);

-- GymGen
create table gyms (
  id uuid primary key,
  code text not null unique check (code ~ '^[A-Z0-9]{4,8}$'),
  name text not null check (length(name) between 2 and 60),
  owner_id text not null references "user"(id),
  upi text,
  gstin text,
  grace_days int not null default 5 check (grace_days between 0 and 30),
  refer_pct int not null default 0 check (refer_pct between 0 and 100),
  off_days int[] not null default '{}',
  status text not null default 'active' check (status in ('active', 'read_only')),
  created_at timestamptz not null default now()
);

-- Server-only. Never returned by any endpoint.
create table gym_secrets (
  gym_id uuid primary key references gyms(id) on delete cascade,
  desk_password_hash text,
  desk_fails int not null default 0,
  desk_locked_until timestamptz
);

create table plans (
  gym_id uuid not null references gyms(id) on delete cascade,
  name text not null,
  months int not null check (months between 1 and 24),
  fee int not null check (fee > 0),
  primary key (gym_id, name)
);

create table profiles (
  user_id text primary key references "user"(id) on delete cascade,
  phone text unique check (phone ~ '^[6-9][0-9]{9}$'),
  name text not null
);

create table memberships (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  user_id text not null references "user"(id) on delete cascade,
  role text not null check (role in ('member', 'trainer', 'owner')),
  plan text,
  fee int check (fee is null or fee >= 0),
  due date,
  approved boolean not null default false,
  frozen_until date,
  trainer_id uuid references memberships(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (gym_id, user_id)
);

-- One visit per member per gym day (IST), enforced here, not in the app.
create table visits (
  id uuid primary key,
  membership_id uuid not null references memberships(id) on delete cascade,
  at timestamptz not null default now(),
  day date not null,
  unique (membership_id, day)
);

-- Locked desk mode: a front-desk phone or tablet signs in with the gym code
-- and the desk password. Tokens are stored hashed.
create table desk_sessions (
  token_hash text primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  label text not null default 'Front desk',
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);

-- The code on the desk screen. Valid for 6 hours from issue.
create table desk_codes (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  short_code text not null check (short_code ~ '^[0-9]{6}$'),
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null,
  check (expires_at > issued_at)
);
create index desk_codes_live on desk_codes (gym_id, expires_at desc);

-- Money. Each write carries an idempotency key so a retry never pays twice.
create table payments (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  membership_id uuid not null references memberships(id) on delete cascade,
  amount int not null check (amount > 0),
  method text not null check (method in ('cash', 'upi', 'card')),
  ref text not null default '',
  plan text,
  idempotency_key text not null,
  recorded_by text not null references "user"(id),
  at timestamptz not null default now(),
  unique (gym_id, idempotency_key)
);

create table payment_claims (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  membership_id uuid not null references memberships(id) on delete cascade,
  utr text not null check (utr ~ '^[0-9]{12}$'),
  state text not null default 'waiting' check (state in ('waiting', 'ok', 'rejected')),
  payment_id uuid references payments(id),
  at timestamptz not null default now(),
  unique (gym_id, utr)
);

create table referrals (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  from_membership uuid not null references memberships(id) on delete cascade,
  name text not null,
  phone text not null check (phone ~ '^[6-9][0-9]{9}$'),
  joined_membership uuid references memberships(id) on delete set null,
  state text not null default 'waiting' check (state in ('waiting', 'approved', 'declined', 'rewarded')),
  at timestamptz not null default now(),
  unique (gym_id, phone)
);

create table announcements (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  title text not null,
  body text not null default '',
  audience text not null default 'all',
  at timestamptz not null default now()
);

create table crews (
  id uuid primary key,
  gym_id uuid not null references gyms(id) on delete cascade,
  name text not null,
  keep_days int not null default 30 check (keep_days between 1 and 365)
);
create table crew_members (
  crew_id uuid not null references crews(id) on delete cascade,
  membership_id uuid not null references memberships(id) on delete cascade,
  primary key (crew_id, membership_id)
);
create table messages (
  id uuid primary key,
  crew_id uuid not null references crews(id) on delete cascade,
  from_membership uuid not null references memberships(id) on delete cascade,
  text text not null check (length(text) between 1 and 2000),
  at timestamptz not null default now()
);

create table devices (
  user_id text not null references "user"(id) on delete cascade,
  fcm_token text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, fcm_token)
);

create table audit_log (
  id bigserial primary key,
  gym_id uuid references gyms(id) on delete cascade,
  actor text,
  action text not null,
  detail jsonb not null default '{}',
  at timestamptz not null default now()
);
