-- Roles y privilegios de PostgreSQL (privilegio mínimo).
-- Flyway ejecuta este script después de CADA migrate, así que es idempotente:
-- reaplica los GRANT aunque se agreguen tablas o se restaure un respaldo.
--
--   sruu_app       grupo de la API: DML sobre las tablas de negocio, sin DDL.
--                  En la bitácora (audit_log) solo SELECT e INSERT.
--   sruu_readonly  grupo de consulta y reportes: SELECT sin tokens ni hashes.
--   sruu_auditor   grupo de auditoría: SELECT solo sobre las tablas de auditoría.
--
-- El dueño de las tablas es el usuario con el que corre Flyway (spring.flyway.user).
-- El usuario de conexión de la API se crea si se definen los placeholders
-- app_db_user / app_db_password (SRUU_DB_APP_USER / SRUU_DB_APP_PASSWORD).
-- Requiere que el dueño tenga CREATEROLE; si no, se avisa y se sigue.

do $roles$
declare
  r text;
begin
  foreach r in array array['sruu_app', 'sruu_readonly', 'sruu_auditor'] loop
    if not exists (select 1 from pg_roles where rolname = r) then
      begin
        execute format('create role %I nologin', r);
      exception when insufficient_privilege then
        raise warning 'Sin CREATEROLE: no se creó el rol %, créalo un DBA', r;
      end;
    end if;
  end loop;
end $roles$;

do $grants$
declare
  db text := current_database();
  sensitive text[] := array['verification_tokens', 'password_reset_tokens',
                            'revoked_tokens', 'active_sessions'];
  audit_tables text[] := array['audit_log', 'audit_data_change'];
  t text;
  user_cols text;
begin
  if not exists (select 1 from pg_roles where rolname = 'sruu_app') then
    return;
  end if;

  -- Nadie más que los grupos de SRUU entra a la base ni crea objetos en public.
  execute format('revoke all on database %I from public', db);
  execute format('grant connect, temporary on database %I to sruu_app', db);
  execute format('grant connect on database %I to sruu_readonly, sruu_auditor', db);
  revoke create on schema public from public;
  grant usage on schema public to sruu_app, sruu_readonly, sruu_auditor;

  -- API: DML en todo, salvo la bitácora (solo lectura e inserción) y el
  -- historial de cambios (lo escribe un trigger SECURITY DEFINER).
  grant select, insert, update, delete on all tables in schema public to sruu_app;
  grant usage, select on all sequences in schema public to sruu_app;
  revoke update, delete, truncate on audit_log from sruu_app;
  revoke all on audit_data_change from sruu_app;
  revoke all on flyway_schema_history from sruu_app;
  grant select on flyway_schema_history to sruu_app;
  -- Catálogo RBAC: la API lo lee; los cambios de roles/permisos son migraciones.
  revoke insert, update, delete on roles, permissions, role_permissions from sruu_app;
  revoke execute on all functions in schema public from public;
  grant execute on all functions in schema public to sruu_app;

  -- Consulta y reportes: todo en lectura salvo secretos.
  grant select on all tables in schema public to sruu_readonly;
  foreach t in array sensitive loop
    execute format('revoke select on %I from sruu_readonly', t);
  end loop;
  select string_agg(quote_ident(column_name), ', ' order by ordinal_position) into user_cols
  from information_schema.columns
  where table_schema = 'public' and table_name = 'users' and column_name <> 'password_hash';
  revoke select on users from sruu_readonly;
  execute format('grant select (%s) on users to sruu_readonly', user_cols);

  -- Auditoría.
  foreach t in array audit_tables loop
    execute format('grant select on %I to sruu_auditor', t);
  end loop;
  grant select on users, roles, permissions, user_roles to sruu_auditor;
  revoke select on users from sruu_auditor;
  execute format('grant select (%s) on users to sruu_auditor', user_cols);
end $grants$;

-- Usuario de conexión de la API (opcional; vacío en pruebas y en ./mvnw local).
do $login$
declare
  -- Flyway sustituye los placeholders solo fuera de cadenas $tag$; por eso van
  -- entre comillas simples (la contraseña no puede llevar comillas simples).
  login_name text := '${app_db_user}';
  login_pass text := '${app_db_password}';
begin
  if login_name = '' then
    return;
  end if;
  if login_pass = '' then
    raise exception 'Define SRUU_DB_APP_PASSWORD para el usuario %', login_name;
  end if;
  begin
    if exists (select 1 from pg_roles where rolname = login_name) then
      execute format('alter role %I with login password %L', login_name, login_pass);
      if not pg_has_role(login_name, 'sruu_app', 'member') then
        execute format('grant sruu_app to %I', login_name);
      end if;
    else
      execute format('create role %I with login password %L in role sruu_app', login_name, login_pass);
    end if;
    execute format('alter role %I nosuperuser nocreatedb nocreaterole noreplication', login_name);
    -- Una consulta trabada o una transacción abierta no deben acaparar la base.
    execute format('alter role %I set statement_timeout = %L', login_name, '30s');
    execute format('alter role %I set idle_in_transaction_session_timeout = %L', login_name, '60s');
    execute format('alter role %I set lock_timeout = %L', login_name, '10s');
  exception when insufficient_privilege then
    raise warning 'Sin CREATEROLE: crea el usuario % a mano (ver docs/base-de-datos.md)', login_name;
  end;
end $login$;
