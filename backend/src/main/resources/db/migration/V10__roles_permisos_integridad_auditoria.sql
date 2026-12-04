-- Base de datos gestionada:
--   1. Roles y permisos de la aplicación (RBAC) en tablas, en lugar de las
--      columnas booleanas perm_* de users.
--   2. Integridad: CHECK para los estados, montos no negativos, updated_at e
--      índices para las llaves foráneas que se consultan.
--   3. Auditoría: bitácora de negocio inmutable con contexto de la petición y
--      una tabla de cambios de datos llenada por triggers.
-- Los roles de PostgreSQL (quién se conecta y con qué privilegios) se aplican
-- en afterMigrate.sql para que se reapliquen en cada arranque.

-- =====================================================================
-- 1. RBAC
-- =====================================================================

create table roles (
  id          smallint     generated always as identity primary key,
  code        varchar(30)  not null unique check (code ~ '^[A-Z_]+$'),
  name        varchar(60)  not null,
  description varchar(250) not null,
  -- Los roles del sistema los usa el código; no se borran desde la aplicación.
  system      boolean      not null default true,
  created_at  timestamptz  not null default now(),
  updated_at  timestamptz  not null default now());
comment on table roles is 'Roles de la aplicación (RBAC). Un usuario puede tener varios (RN-02).';

create table permissions (
  id          smallint     generated always as identity primary key,
  code        varchar(60)  not null unique check (code ~ '^[a-z_]+\.[a-z_]+$'),
  module      varchar(30)  not null,
  description varchar(250) not null,
  created_at  timestamptz  not null default now());
comment on table permissions is 'Acciones protegidas; el código valida contra estos códigos (modulo.accion).';

create table role_permissions (
  role_id       smallint not null references roles (id) on delete cascade,
  permission_id smallint not null references permissions (id) on delete cascade,
  primary key (role_id, permission_id));
create index ix_role_permissions_permission on role_permissions (permission_id);

create table user_roles (
  user_id    uuid        not null references users (id) on delete cascade,
  role_id    smallint    not null references roles (id) on delete restrict,
  granted_at timestamptz not null default now(),
  -- Administrador que otorgó el rol; null para altas del sistema o migración.
  granted_by uuid        references users (id) on delete set null,
  primary key (user_id, role_id));
create index ix_user_roles_role on user_roles (role_id);
comment on table user_roles is 'Asignación de roles por cuenta. Suspender un permiso = quitar la fila.';

insert into roles (code, name, description) values
  ('RENTADOR',  'Rentador',      'Busca y solicita útiles en renta.'),
  ('VENDEDOR',  'Vendedor',      'Publica sus útiles y gestiona sus solicitudes.'),
  ('RECEPCION', 'Recepción',     'Personal que recibe y entrega artículos con QR.'),
  ('ADMIN',     'Administrador', 'Modera el catálogo, gestiona cuentas y consulta la bitácora.');

insert into permissions (code, module, description) values
  ('rental.request',       'rentas',          'Solicitar, pagar y cancelar rentas propias.'),
  ('rental.view_any',      'rentas',          'Consultar cualquier renta y su historial.'),
  ('listing.publish',      'publicaciones',   'Crear, editar y pausar publicaciones propias.'),
  ('listing.moderate',     'publicaciones',   'Moderar o retirar cualquier publicación.'),
  ('reception.operate',    'recepcion',       'Validar QR, recibir y entregar artículos.'),
  ('incident.report_any',  'incidencias',     'Registrar incidencias de rentas ajenas.'),
  ('incident.manage',      'incidencias',     'Revisar y resolver incidencias.'),
  ('user.manage',          'usuarios',        'Listar cuentas.'),
  ('role.assign',          'usuarios',        'Otorgar o suspender roles de una cuenta.'),
  ('category.manage',      'catalogo',        'Crear, editar y desactivar categorías.'),
  ('report.moderate',      'moderacion',      'Atender reportes de cuentas, publicaciones y mensajes.'),
  ('chat.moderate',        'moderacion',      'Cerrar conversaciones.'),
  ('notification.send',    'notificaciones',  'Enviar avisos a otras cuentas.'),
  ('metrics.read',         'reportes',        'Consultar métricas administrativas.'),
  ('audit.read',           'auditoria',       'Consultar la bitácora de auditoría.');

insert into role_permissions (role_id, permission_id)
select r.id, p.id
from roles r
join permissions p on (r.code, p.code) in (
  ('RENTADOR',  'rental.request'),
  ('VENDEDOR',  'listing.publish'),
  ('RECEPCION', 'reception.operate'),
  ('RECEPCION', 'rental.view_any'),
  ('RECEPCION', 'incident.report_any'),
  ('ADMIN',     'rental.view_any'),
  ('ADMIN',     'listing.moderate'),
  ('ADMIN',     'incident.manage'),
  ('ADMIN',     'user.manage'),
  ('ADMIN',     'role.assign'),
  ('ADMIN',     'category.manage'),
  ('ADMIN',     'report.moderate'),
  ('ADMIN',     'chat.moderate'),
  ('ADMIN',     'notification.send'),
  ('ADMIN',     'metrics.read'),
  ('ADMIN',     'audit.read'));

-- Migra las banderas perm_* existentes a user_roles y las elimina.
insert into user_roles (user_id, role_id, granted_at)
select u.id, r.id, coalesce(u.verified_at, u.created_at)
from users u
join roles r on (r.code = 'RENTADOR'  and u.perm_renter)
             or (r.code = 'VENDEDOR'  and u.perm_seller)
             or (r.code = 'RECEPCION' and u.perm_reception)
             or (r.code = 'ADMIN'     and u.perm_admin);

alter table users
  drop column perm_renter,
  drop column perm_seller,
  drop column perm_reception,
  drop column perm_admin;

-- Vista de apoyo para consultas y reportes: permisos efectivos por cuenta.
create view v_user_permissions as
select ur.user_id, r.code as role_code, p.code as permission_code
from user_roles ur
join roles r on r.id = ur.role_id
join role_permissions rp on rp.role_id = r.id
join permissions p on p.id = rp.permission_id;

-- =====================================================================
-- 2. Integridad
-- =====================================================================

-- Las restricciones se crean NOT VALID (aplican a toda fila nueva o editada)
-- y luego se intenta validar lo existente; si una base vieja trae datos
-- heredados fuera de rango, la migración no se cae: queda un WARNING.
create function pg_temp.add_check(tbl text, name text, expr text) returns void
language plpgsql as $$
begin
  execute format('alter table %I add constraint %I check (%s) not valid', tbl, name, expr);
  begin
    execute format('alter table %I validate constraint %I', tbl, name);
  exception when check_violation then
    raise warning 'Datos existentes no cumplen %.%: se validará solo en filas nuevas', tbl, name;
  end;
end $$;

select pg_temp.add_check('users', 'ck_users_status',
  $c$status in ('PENDIENTE_VERIFICACION', 'VERIFICADA')$c$);
select pg_temp.add_check('users', 'ck_users_role', $c$role in ('NINGUNO', 'USUARIO_BASE')$c$);
select pg_temp.add_check('users', 'ck_users_guarantor_status',
  $c$guarantor_status in ('NONE', 'PENDING', 'APPROVED', 'REJECTED')$c$);
select pg_temp.add_check('users', 'ck_users_credit_balance', 'credit_balance >= 0');

select pg_temp.add_check('listings', 'ck_listings_status',
  $c$status in ('ACTIVE', 'PAUSED', 'REMOVED')$c$);
select pg_temp.add_check('listings', 'ck_listings_amounts', 'min_price >= 0 and late_fee >= 0');
select pg_temp.add_check('listing_prices', 'ck_listing_prices_period',
  $c$period in ('HOUR', 'DAY', 'WEEK')$c$);
select pg_temp.add_check('listing_prices', 'ck_listing_prices_amount', 'amount >= 0');
select pg_temp.add_check('listing_images', 'ck_listing_images_position', 'position >= 0');

select pg_temp.add_check('rentals', 'ck_rentals_status', $c$status in (
  'PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'REQUESTED', 'PAID', 'CONFIRMED',
  'IN_RECEPTION', 'DELIVERED', 'ON_RENT', 'RETURNED', 'COMPLETED', 'CANCELLED', 'INCIDENT')$c$);
select pg_temp.add_check('rentals', 'ck_rentals_period',
  $c$period is null or period in ('HOUR', 'DAY', 'WEEK')$c$);
select pg_temp.add_check('rentals', 'ck_rentals_amounts',
  'payment_amount >= 0 and late_fee_charged >= 0 and (unit_price is null or unit_price >= 0)');
select pg_temp.add_check('rentals', 'ck_rentals_dates',
  'due_at is null or start_at is null or due_at >= start_at');

select pg_temp.add_check('incidents', 'ck_incidents_status',
  $c$status in ('OPEN', 'IN_REVIEW', 'RESOLVED')$c$);
select pg_temp.add_check('incidents', 'ck_incidents_type',
  $c$type is null or type in ('DAMAGE', 'DELAY', 'MISSING', 'NOT_DELIVERED')$c$);
select pg_temp.add_check('reports', 'ck_reports_status',
  $c$status in ('PENDING', 'RESOLVED', 'DISMISSED')$c$);
select pg_temp.add_check('chat_conversations', 'ck_chat_conversations_status',
  $c$status in ('OPEN', 'CLOSED')$c$);
select pg_temp.add_check('chat_reports', 'ck_chat_reports_status',
  $c$status in ('PENDING', 'RESOLVED', 'DISMISSED')$c$);
select pg_temp.add_check('balance_movements', 'ck_balance_movements_type',
  $c$type in ('CREDIT', 'DEBIT')$c$);

-- updated_at mantenido por la base de datos en las tablas que se editan.
create function set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

do $$
declare
  t text;
begin
  foreach t in array array['users', 'listings', 'rentals', 'categories', 'reports',
                           'chat_conversations'] loop
    execute format('alter table %I add column updated_at timestamptz not null default now()', t);
    execute format('update %I set updated_at = created_at', t);
    execute format('create trigger trg_%s_updated_at before update on %I '
                   'for each row execute function set_updated_at()', t, t);
  end loop;
end $$;
create trigger trg_roles_updated_at before update on roles
  for each row execute function set_updated_at();

-- Índices para llaves foráneas usadas en búsquedas y en borrados en cascada.
create index ix_listings_owner on listings (owner_id);
create index ix_listings_category_id on listings (category_id);
create index ix_favorites_listing on favorites (listing_id);
create index ix_chat_messages_sender on chat_messages (sender_id);
create index ix_chat_reports_reporter on chat_reports (reporter_id);
create index ix_chat_reports_message on chat_reports (message_id);
create index ix_reviews_listing on reviews (listing_id);
create index ix_rental_events_actor on rental_events (actor_id);

-- =====================================================================
-- 3. Auditoría
-- =====================================================================

-- 3a. Bitácora de negocio (HU-26, HU-48): contexto de la petición.
alter table audit_log
  add column ip_address varchar(45),
  add column user_agent varchar(300),
  add column request_id varchar(64);
create index ix_audit_log_actor on audit_log (actor_id, created_at desc);
create index ix_audit_log_target on audit_log (target_type, target_id);
comment on table audit_log is
  'Bitácora de acciones de negocio. Solo inserción: UPDATE/DELETE bloqueados por trigger.';

-- Inmutable. La única modificación permitida es la del FK "on delete set null"
-- (actor_id -> null) cuando se elimina físicamente una cuenta.
create function audit_log_immutable() returns trigger
language plpgsql as $$
begin
  if tg_op = 'UPDATE'
     and new.actor_id is null
     and to_jsonb(old) - 'actor_id' = to_jsonb(new) - 'actor_id' then
    return new;
  end if;
  raise exception 'audit_log es de solo inserción (% bloqueado)', tg_op
    using errcode = 'insufficient_privilege';
end $$;
create trigger trg_audit_log_immutable before update or delete on audit_log
  for each row execute function audit_log_immutable();

-- 3b. Cambios de datos: quién cambió qué fila, antes y después.
create table audit_data_change (
  id             bigint       generated always as identity primary key,
  occurred_at    timestamptz  not null default clock_timestamp(),
  table_name     varchar(63)  not null,
  operation      varchar(6)   not null check (operation in ('INSERT', 'UPDATE', 'DELETE')),
  row_id         varchar(80),
  changed_fields text[],
  old_data       jsonb,
  new_data       jsonb,
  -- Usuario de PostgreSQL conectado (session_user: la función del trigger es
  -- SECURITY DEFINER y current_user sería siempre el dueño).
  db_user        varchar(63)  not null default session_user,
  -- Cuenta de la app y petición, propagadas por la conexión (sruu.actor_id / sruu.request_id).
  app_actor_id   uuid,
  request_id     varchar(64),
  transaction_id bigint       not null default txid_current());
create index ix_audit_data_change_row on audit_data_change (table_name, row_id, occurred_at desc);
create index ix_audit_data_change_actor on audit_data_change (app_actor_id, occurred_at desc);
create index ix_audit_data_change_occurred on audit_data_change using brin (occurred_at);
comment on table audit_data_change is
  'Historial de cambios por trigger. Columnas sensibles (hashes) se omiten. Solo inserción.';

-- SECURITY DEFINER: la app no necesita (ni tiene) privilegios sobre la tabla.
-- TG_ARGV[0]: columnas de la llave separadas por coma (row_id).
-- TG_ARGV[1..]: columnas que nunca se copian (hashes, firmas).
create function audit_row_change() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  full_doc jsonb := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
  key_cols text[] := string_to_array(coalesce(tg_argv[0], 'id'), ',');
  excluded text[] := coalesce(tg_argv[1:], '{}');
  old_doc jsonb;
  new_doc jsonb;
  changed text[];
  row_key text;
  actor text := nullif(current_setting('sruu.actor_id', true), '');
  request text := nullif(current_setting('sruu.request_id', true), '');
begin
  select string_agg(full_doc ->> k, ':' order by ord) into row_key
  from unnest(key_cols) with ordinality as c(k, ord);

  if tg_op in ('UPDATE', 'DELETE') then
    old_doc := to_jsonb(old) - excluded - 'updated_at';
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    new_doc := to_jsonb(new) - excluded - 'updated_at';
  end if;

  if tg_op = 'UPDATE' then
    select array_agg(n.key order by n.key) into changed
    from jsonb_each(new_doc) n
    where n.value is distinct from old_doc -> n.key;
    if changed is null then
      return null; -- UPDATE sin cambios reales (o solo en columnas excluidas).
    end if;
    -- Solo se guardan las columnas que cambiaron.
    select jsonb_object_agg(k, old_doc -> k), jsonb_object_agg(k, new_doc -> k)
      into old_doc, new_doc
    from unnest(changed) as c(k);
  end if;

  insert into audit_data_change
    (table_name, operation, row_id, changed_fields, old_data, new_data, db_user,
     app_actor_id, request_id)
  values
    (tg_table_name, tg_op, left(row_key, 80), changed, old_doc, new_doc, session_user,
     case when actor ~ '^[0-9a-fA-F-]{36}$' then actor::uuid end, left(request, 64));
  return null;
end $$;

create function audit_data_change_immutable() returns trigger
language plpgsql as $$
begin
  raise exception 'audit_data_change es de solo inserción (% bloqueado)', tg_op
    using errcode = 'insufficient_privilege';
end $$;
create trigger trg_audit_data_change_immutable before update or delete on audit_data_change
  for each row execute function audit_data_change_immutable();

-- Tablas auditadas. Los hashes de contraseña y las firmas de QR nunca se copian.
create trigger trg_audit_users after insert or update or delete on users
  for each row execute function audit_row_change('id', 'password_hash');
create trigger trg_audit_user_roles after insert or update or delete on user_roles
  for each row execute function audit_row_change('user_id,role_id');
create trigger trg_audit_roles after insert or update or delete on roles
  for each row execute function audit_row_change();
create trigger trg_audit_role_permissions after insert or update or delete on role_permissions
  for each row execute function audit_row_change('role_id,permission_id');
create trigger trg_audit_permissions after insert or update or delete on permissions
  for each row execute function audit_row_change();
create trigger trg_audit_listings after insert or update or delete on listings
  for each row execute function audit_row_change();
create trigger trg_audit_listing_prices after insert or update or delete on listing_prices
  for each row execute function audit_row_change('listing_id,period');
create trigger trg_audit_rentals after insert or update or delete on rentals
  for each row execute function audit_row_change('id', 'qr_signature', 'return_qr_signature');
create trigger trg_audit_incidents after insert or update or delete on incidents
  for each row execute function audit_row_change();
create trigger trg_audit_categories after insert or update or delete on categories
  for each row execute function audit_row_change();
create trigger trg_audit_reports after insert or update or delete on reports
  for each row execute function audit_row_change();
create trigger trg_audit_balance_movements after insert or update or delete on balance_movements
  for each row execute function audit_row_change();
