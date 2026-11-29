-- HU-27 a HU-35: recuperación/cambio de clave, sesiones, avisos,
-- moderación de catálogo, favoritos y bloqueos para la baja de cuenta.

alter table users add column deleted_at timestamptz;

create table password_reset_tokens (
  id uuid primary key,
  user_id uuid not null references users (id) on delete cascade,
  token_hash varchar(64) not null unique,
  failed_attempts integer not null default 0,
  expires_at timestamptz not null,
  used_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null);
create index ix_password_reset_tokens_user on password_reset_tokens (user_id);

create table active_sessions (
  id uuid primary key,
  user_id uuid not null references users (id) on delete cascade,
  jti varchar(64) not null unique,
  device varchar(120) not null,
  created_at timestamptz not null,
  last_access_at timestamptz not null,
  expires_at timestamptz not null,
  revoked_at timestamptz);
create index ix_active_sessions_user on active_sessions (user_id);

create table notifications (
  id uuid primary key,
  user_id uuid not null references users (id) on delete cascade,
  title varchar(120) not null,
  message varchar(500) not null,
  created_at timestamptz not null,
  read_at timestamptz);
create index ix_notifications_user on notifications (user_id, created_at desc);

create table listings (
  id uuid primary key,
  owner_id uuid references users (id) on delete cascade,
  owner_name varchar(120) not null,
  title varchar(120) not null,
  description varchar(1000) not null,
  category varchar(30) not null,
  item_condition varchar(20) not null,
  status varchar(20) not null,
  featured boolean not null default false,
  moderation_reason varchar(500),
  created_at timestamptz not null);
create index ix_listings_status_featured on listings (status, featured);
create index ix_listings_category on listings (category);

create table favorites (
  id uuid primary key,
  user_id uuid not null references users (id) on delete cascade,
  listing_id uuid not null references listings (id) on delete cascade,
  created_at timestamptz not null,
  constraint ux_favorites_user_listing unique (user_id, listing_id));
create index ix_favorites_user on favorites (user_id);

-- Solo se consultan desde AccountService para bloquear la baja (HU-31).
create table rentals (
  id uuid primary key,
  renter_id uuid references users (id) on delete cascade,
  status varchar(30) not null,
  created_at timestamptz not null);
create index ix_rentals_renter_status on rentals (renter_id, status);

create table incidents (
  id uuid primary key,
  rental_id uuid references rentals (id) on delete cascade,
  status varchar(30) not null,
  created_at timestamptz not null);
create index ix_incidents_status on incidents (status);
