-- HU-39 a HU-52: costos de renta, saldo, garantía, devoluciones, créditos,
--reseñas, reportes y métricas administrativas.

alter table listings
  add column late_fee numeric(10,2) not null default 0;

alter table rentals
  add column payment_amount numeric(10,2) not null default 0,
  add column due_at timestamptz,
  add column returned_at timestamptz,
  add column late_fee_charged numeric(10,2) not null default 0,
  add column qr_token uuid,
  add column qr_invalidated boolean not null default false,
  add column cancelled_at timestamptz,
  add column cancelled_by uuid references users (id) on delete set null,
  add column cancellation_reason text,
  add column completed_at timestamptz;

alter table users
  add column credit_balance numeric(10,2) not null default 0,
  add column guarantor_status varchar(20) not null default 'NONE';

alter table notifications
  add column type varchar(40) not null default 'GENERAL',
  add column target_type varchar(40),
  add column target_id uuid;

create table reviews (
  id uuid primary key,
  rental_id uuid not null unique references rentals (id) on delete cascade,
  reviewer_id uuid not null references users (id) on delete cascade,
  seller_id uuid not null references users (id) on delete cascade,
  listing_id uuid references listings (id) on delete set null,
  rating integer not null check (rating between 1 and 5),
  comment text,
  created_at timestamptz not null);
create index ix_reviews_seller_created on reviews (seller_id, created_at desc);
create index ix_reviews_reviewer on reviews (reviewer_id);

create table review_replies (
  id uuid primary key,
  review_id uuid not null unique references reviews (id) on delete cascade,
  seller_id uuid not null references users (id) on delete cascade,
  body text not null,
  created_at timestamptz not null);
create index ix_review_replies_seller on review_replies (seller_id);

create table reports (
  id uuid primary key,
  reporter_id uuid not null references users (id) on delete cascade,
  type varchar(20) not null check (type in ('ACCOUNT', 'PUBLICATION', 'MESSAGE')),
  target_id uuid not null,
  reason text not null,
  status varchar(20) not null default 'PENDING',
  created_at timestamptz not null,
  resolved_at timestamptz);
create index ix_reports_status_created on reports (status, created_at desc);
create index ix_reports_reporter on reports (reporter_id);
create index ix_reports_target on reports (type, target_id);

create table balance_movements (
  id uuid primary key,
  user_id uuid not null references users (id) on delete cascade,
  rental_id uuid references rentals (id) on delete set null,
  type varchar(30) not null,
  amount numeric(10,2) not null,
  description text not null,
  created_at timestamptz not null);
create index ix_balance_movements_user_created on balance_movements (user_id, created_at desc);
create index ix_balance_movements_rental on balance_movements (rental_id);
create index ix_notifications_unread on notifications (user_id, read_at) where read_at is null;
