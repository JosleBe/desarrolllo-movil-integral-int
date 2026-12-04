-- HU-33, HU-34, HU-42 y HU-48: filtros, categorías, auditoría y chat.

create table categories (
  id uuid primary key,
  name varchar(40) not null unique,
  slug varchar(60) not null unique,
  description varchar(250),
  active boolean not null default true,
  created_at timestamptz not null);
create index ix_categories_active on categories (active);

alter table listings
  add column category_id uuid references categories (id) on delete set null,
  add column min_price numeric(10,2) not null default 0,
  add column available boolean not null default true;
create index ix_listings_filters on listings (status, category, min_price, available);

alter table rentals
  add column listing_id uuid references listings (id) on delete cascade,
  add column owner_id uuid references users (id) on delete cascade,
  add column listing_title varchar(120),
  add column renter_name varchar(120),
  add column owner_name varchar(120);
create index ix_rentals_listing_renter on rentals (listing_id, renter_id, status);

create table audit_log (
  id uuid primary key,
  actor_id uuid references users (id) on delete set null,
  actor_name varchar(120) not null,
  action varchar(40) not null,
  target_type varchar(40) not null,
  target_id varchar(80),
  previous_state varchar(120),
  new_state varchar(120),
  reason varchar(500),
  created_at timestamptz not null);
create index ix_audit_log_created on audit_log (created_at desc);
create index ix_audit_log_action on audit_log (action);

create table chat_conversations (
  id uuid primary key,
  listing_id uuid not null references listings (id) on delete cascade,
  listing_title varchar(120) not null,
  seller_id uuid not null references users (id) on delete cascade,
  seller_name varchar(120) not null,
  renter_id uuid not null references users (id) on delete cascade,
  renter_name varchar(120) not null,
  status varchar(20) not null default 'OPEN',
  created_at timestamptz not null,
  closed_at timestamptz);
create index ix_chat_conversations_participants on chat_conversations (renter_id, seller_id, created_at desc);
alter table chat_conversations
  add constraint ux_chat_conversations_listing_renter unique (listing_id, renter_id);

create table chat_messages (
  id uuid primary key,
  conversation_id uuid not null references chat_conversations (id) on delete cascade,
  sender_id uuid not null references users (id) on delete cascade,
  sender_name varchar(120) not null,
  body varchar(1000) not null,
  sent_at timestamptz not null,
  read_at timestamptz);
create index ix_chat_messages_conversation on chat_messages (conversation_id, sent_at);

create table chat_reports (
  id uuid primary key,
  conversation_id uuid not null references chat_conversations (id) on delete cascade,
  message_id uuid not null references chat_messages (id) on delete cascade,
  reporter_id uuid not null references users (id) on delete cascade,
  reason varchar(500) not null,
  status varchar(20) not null default 'PENDING',
  created_at timestamptz not null);
create index ix_chat_reports_status on chat_reports (status, created_at desc);

insert into categories (id, name, slug, description, active, created_at)
values
  (gen_random_uuid(), 'Calculadora', 'calculator', 'Calculadoras científicas y básicas', true, now()),
  (gen_random_uuid(), 'Estuche de dibujo', 'drawing_kit', 'Material de dibujo técnico', true, now()),
  (gen_random_uuid(), 'Laptop', 'laptop', 'Computadoras portátiles', true, now()),
  (gen_random_uuid(), 'Multímetro', 'multimeter', 'Instrumentos de medición', true, now()),
  (gen_random_uuid(), 'Libro', 'book', 'Libros y textos académicos', true, now()),
  (gen_random_uuid(), 'Otro', 'other', 'Artículos académicos varios', true, now())
on conflict (name) do nothing;
