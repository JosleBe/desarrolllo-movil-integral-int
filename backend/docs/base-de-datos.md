# Base de datos, roles, auditoría y logs

PostgreSQL 17 con migraciones Flyway en `src/main/resources/db/migration`.
Este documento cubre lo que agrega `V10__roles_permisos_integridad_auditoria.sql`
y `afterMigrate.sql`.

## 1. Dos niveles de "roles"

| Nivel | Dónde vive | Para qué |
|---|---|---|
| **Roles de la aplicación (RBAC)** | tablas `roles`, `permissions`, `role_permissions`, `user_roles` | Qué puede hacer cada cuenta de SRUU en la API. |
| **Roles de PostgreSQL** | `sruu_app`, `sruu_readonly`, `sruu_auditor` (+ usuarios de conexión) | Con qué privilegios se conecta cada proceso o persona a la base. |

### 1.1 RBAC de la aplicación

```
users ──< user_roles >── roles ──< role_permissions >── permissions
          (granted_at,
           granted_by)
```

| Rol | Permisos |
|---|---|
| `RENTADOR` | `rental.request` |
| `VENDEDOR` | `listing.publish` |
| `RECEPCION` | `reception.operate`, `rental.view_any`, `incident.report_any` |
| `ADMIN` | `rental.view_any`, `listing.moderate`, `incident.manage`, `user.manage`, `role.assign`, `category.manage`, `report.moderate`, `chat.moderate`, `notification.send`, `metrics.read`, `audit.read` |

- El código valida **permisos**, no roles: `userService.requirePermission(id, PermissionCodes.AUDIT_READ)`.
  Cambiar qué rol tiene un permiso es una fila en `role_permissions` (vía migración), sin tocar Java.
- Una cuenta puede tener varios roles; Rentador y Vendedor son independientes (RN-02).
- Suspender/reactivar un permiso (HU-24/25) quita o agrega la fila en `user_roles` y guarda quién lo otorgó (`granted_by`).
- La V10 migró las antiguas columnas `perm_renter`, `perm_seller`, `perm_reception` y `perm_admin` a `user_roles` y las eliminó.
- La respuesta de la API no cambió: `permissions: {renter, seller, reception, admin}` se calcula a partir de los roles.
- Vista `v_user_permissions`: permisos efectivos por cuenta, útil para reportes.

### 1.2 Roles de PostgreSQL (privilegio mínimo)

| Rol | Privilegios |
|---|---|
| dueño (`SRUU_DB_USER`, p. ej. `sruu`) | Dueño de las tablas. Solo lo usa **Flyway** para migrar. |
| `sruu_app` (grupo) | `SELECT/INSERT/UPDATE/DELETE` en las tablas de negocio. Sin DDL. En `audit_log` solo `SELECT/INSERT`. Sin acceso a `audit_data_change`. Solo lectura del catálogo RBAC. |
| `sruu_api` (login, `SRUU_DB_APP_USER`) | Miembro de `sruu_app`. Es el usuario con el que se conecta la API. Tiene `statement_timeout=30s`, `idle_in_transaction_session_timeout=60s`, `lock_timeout=10s`. |
| `sruu_readonly` (grupo) | `SELECT` para reportes, **sin** tablas de tokens/sesiones y sin `users.password_hash`. |
| `sruu_auditor` (grupo) | `SELECT` solo sobre `audit_log`, `audit_data_change` y datos básicos de cuentas y roles. |

`afterMigrate.sql` corre después de **cada** migrate (en cada arranque): crea los grupos
si faltan, reaplica los `GRANT/REVOKE` (así una tabla nueva queda cubierta sola) y
crea o actualiza el usuario de la API con la contraseña de `SRUU_DB_APP_PASSWORD`.
También quita a `PUBLIC` el acceso a la base y el `CREATE` en el esquema `public`.

Variables:

| Variable | Uso |
|---|---|
| `SPRING_FLYWAY_USER` / `SPRING_FLYWAY_PASSWORD` | Dueño del esquema para migrar. Si no se definen, Flyway usa la conexión de la API (modo de un solo usuario: `./mvnw` local y pruebas). |
| `SRUU_DB_APP_USER` / `SRUU_DB_APP_PASSWORD` | Usuario de la API que crea `afterMigrate.sql` (vacío = no se crea). Sin comillas simples en la contraseña. |
| `SRUU_DB_USER` / `SRUU_DB_PASSWORD` | Conexión de la API. En `docker compose` apuntan al usuario de la API. |

Para dar acceso de consulta a una persona:

```sql
create role ana login password '...' in role sruu_readonly;   -- o sruu_auditor
```

> Si el dueño no tiene `CREATEROLE` (p. ej. una base administrada), `afterMigrate.sql`
> deja un `WARNING` y sigue; un DBA crea los roles con el mismo SQL a mano.

## 2. Integridad

- `CHECK` en todos los estados (`users.status`, `rentals.status`, `listings.status`,
  `incidents.status/type`, `reports.status`, periodos de renta, etc.) y montos `>= 0`.
  Se crean `NOT VALID` y luego se validan: si una base vieja trae datos fuera de rango,
  la migración no falla, avisa y la regla aplica a filas nuevas o editadas.
  **Al agregar un valor a un enum de Java hay que ampliar su `CHECK` en una migración.**
- `updated_at` mantenido por trigger en `users`, `listings`, `rentals`, `categories`,
  `reports`, `chat_conversations` y `roles`.
- Índices para las llaves foráneas consultadas (`listings.owner_id`, `favorites.listing_id`,
  `chat_messages.sender_id`, `audit_log.actor_id`, …).

## 3. Auditoría

### 3.1 `audit_log` — acciones de negocio (HU-26, HU-48)

Lo escribe `AuditService.record(...)`: quién, qué acción, sobre qué objeto, estado
anterior/nuevo y motivo. Ahora también guarda `ip_address`, `user_agent` y
`request_id` de la petición. Es **inmutable**: un trigger bloquea `UPDATE` y `DELETE`
incluso para el dueño (la única excepción es el `on delete set null` de `actor_id`
si se borra físicamente una cuenta). La búsqueda de `/admin/audit` filtra en la base.

### 3.2 `audit_data_change` — cambios de datos por trigger

Cada `INSERT/UPDATE/DELETE` en `users`, `user_roles`, `roles`, `permissions`,
`role_permissions`, `listings`, `listing_prices`, `rentals`, `incidents`,
`categories`, `reports` y `balance_movements` deja una fila con:

| Columna | Contenido |
|---|---|
| `table_name`, `operation`, `row_id` | Qué fila cambió |
| `changed_fields`, `old_data`, `new_data` | En `UPDATE` solo las columnas que cambiaron |
| `db_user` | Usuario de PostgreSQL conectado (API, Flyway, DBA…) |
| `app_actor_id`, `request_id` | Cuenta de SRUU y petición HTTP que lo causaron |
| `occurred_at`, `transaction_id` | Cuándo y en qué transacción |

- Nunca se copian `users.password_hash` ni las firmas de QR.
- La función es `SECURITY DEFINER`: la API escribe ahí sin tener privilegios sobre la tabla.
- `app_actor_id` y `request_id` llegan porque `AuditContextDataSource` ejecuta
  `set_config('sruu.actor_id', …)` y `set_config('sruu.request_id', …)` cada vez que
  la API toma una conexión del pool (una consulta extra por préstamo).

Consultas útiles:

```sql
-- Historial de una renta
select occurred_at, operation, changed_fields, old_data, new_data, app_actor_id
from audit_data_change where table_name = 'rentals' and row_id = '<uuid>' order by id;

-- Todo lo que hizo una cuenta en una petición
select * from audit_data_change where request_id = '<X-Request-Id>';

-- Cambios hechos fuera de la API (a mano o por migración)
select * from audit_data_change where db_user <> 'sruu_api' order by id desc;
```

## 4. Logs

### 4.1 API (Spring Boot / Logback, `logback-spring.xml`)

- Cada petición recibe un `requestId` (o usa el `X-Request-Id` que envíe el cliente) y
  se devuelve en la cabecera `X-Request-Id`. Ese id aparece en cada línea de log, en
  `audit_log.request_id` y en `audit_data_change.request_id`: con él se une todo.
- Logger `sruu.http`: una línea por petición (método, ruta, estado, duración). Sin
  query string ni cuerpos. `/actuator/health` no se registra.
- Logger `sruu.security`: inicios de sesión correctos y fallidos (correo enmascarado
  `l***@utez.edu.mx`), cierres de sesión, accesos denegados por permiso y cambios de rol.
- **Desarrollo** (sin perfil): consola legible con `[requestId userId]`.
- **Producción** (`SPRING_PROFILES_ACTIVE=prod`): JSON ECS en consola y en archivos
  rotados de `SRUU_LOG_DIR` (`/app/logs`, volumen `backend-logs`):
  - `sruu.json.log`: todo, 20 MB por archivo, 30 días, máx. 2 GB, comprimido.
  - `security.json.log`: solo `sruu.security`, 180 días.
- Docker rota también la salida de los contenedores (`json-file`, 5 × 20 MB).

| Variable | Por defecto | Uso |
|---|---|---|
| `SRUU_LOG_LEVEL` | `INFO` | Nivel de `mx.edu.utez.sruu` |
| `SRUU_LOG_SQL` | `WARN` | `DEBUG` muestra el SQL de Hibernate |
| `SRUU_LOG_SQL_PARAMS` | `WARN` | `TRACE` muestra los parámetros (solo desarrollo: pueden traer datos personales) |
| `SRUU_LOG_DIR` | `logs` | Carpeta de los archivos (solo perfil `prod`) |

### 4.2 PostgreSQL

`docker-compose*.yml` arranca PostgreSQL con: conexiones y desconexiones,
todo DDL (`log_statement=ddl`), consultas de más de 500 ms, esperas por bloqueo y un
prefijo con hora, PID, usuario, base y aplicación (`sruu-backend` vía `ApplicationName`).

```bash
docker compose logs -f db
```

## 5. Bases que ya existen

- **Desarrollo con `docker compose`**: no hace falta borrar el volumen. Al arrancar,
  Flyway aplica la V10 con `sruu` y `afterMigrate.sql` crea `sruu_api`.
- **Producción**: agrega `SRUU_DB_APP_PASSWORD` (y opcionalmente `SRUU_DB_APP_USER`)
  a `.env` antes de `docker compose -f docker-compose.prod.yml up -d --build`.
  Haz un respaldo antes: `docker compose -f docker-compose.prod.yml exec db pg_dump -U "$SRUU_DB_USER" sruu > respaldo.sql`.
