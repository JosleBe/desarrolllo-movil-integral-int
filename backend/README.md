# SRUU — Backend

Spring Boot 4.1 · Java 21 · PostgreSQL 17 · Flyway · Spring Security (JWT HS256) · BCrypt.

## Correr en local
```bash
docker compose up -d db mail                     # desde la raíz del repo
./mvnw spring-boot:run                           # perfil dev; API en http://localhost:8085/api
```
- Base de datos: `localhost:55432` (usuario/clave/base `sruu`).
- Roles y permisos, auditoría, usuarios de PostgreSQL y logs: [`docs/base-de-datos.md`](docs/base-de-datos.md).
- Bandeja de correo (Mailpit): http://localhost:8025

## Pruebas
```bash
./mvnw test     # usa Testcontainers: necesita Docker encendido
```
| Paquete de pruebas | Cubre |
|---|---|
| `unitarias` | Firma y formato del QR, unidades por periodo de renta |
| `modulo02publicaciones` | HU-05 a HU-11: permisos, publicar, pausar, borrar, disponibilidad por fechas |
| `modulo03pagosqr` | HU-12 a HU-17, HU-36 a HU-38: solicitar, aprobar, pagar, boleto, cancelar, ganancias |
| `modulo04recepcion` | HU-17 a HU-21: validar QR, recibir, entregar, devolver, retornar |
| `modulo05administracion` | HU-22 a HU-26: incidencias, permisos con motivo, bitácora |
| `modulo09complementos` | Subida y optimización de fotos, reseñas por publicación y renta, reportes con etiqueta, rentas para Admin/Recepción |
| `unitarias.S3ImageStorageTest` | Almacenamiento S3 contra un RustFS real (Testcontainers) |
| `integracione2e` | Ciclo completo de una renta por HTTP con los cuatro roles |
| `auth`, `account`, `user`, `listing`, `category`, `freddyalicia` | Flujos por equipo (HU-01 a HU-04, HU-27 a HU-52) |

## Configuración
| Variable | Por defecto | Uso |
|---|---|---|
| `SRUU_DB_URL` / `SRUU_DB_USER` / `SRUU_DB_PASSWORD` | `jdbc:postgresql://localhost:55432/sruu`, `sruu`, `sruu` | Conexión de la API a PostgreSQL |
| `SPRING_FLYWAY_USER` / `SPRING_FLYWAY_PASSWORD` | (la conexión de la API) | Dueño del esquema con el que migra Flyway |
| `SRUU_DB_APP_USER` / `SRUU_DB_APP_PASSWORD` | vacío | Usuario de privilegio mínimo que crea `afterMigrate.sql` para la API |
| `SPRING_PROFILES_ACTIVE` | vacío (`dev` con `spring-boot:run`) | Ambiente: `dev` (rama develop), `qa` (rama test) o `prod` (rama main). Ver [`docs/ambientes.md`](../docs/ambientes.md) |
| `SRUU_LOG_LEVEL` / `SRUU_LOG_SQL` / `SRUU_LOG_DIR` | `INFO` / `WARN` / `logs` | Niveles y carpeta de logs |
| `SRUU_JWT_SECRET` | clave de desarrollo | Clave HMAC (≥ 32 bytes). **Obligatoria en producción.** |
| `SRUU_JWT_TTL` | `8h` | Vigencia de la sesión |
| `SRUU_MAIL_HOST` / `SRUU_MAIL_PORT` | `localhost` / `1025` | SMTP |
| `SRUU_CORS_ORIGINS` | `http://localhost:*` | Orígenes permitidos |
| `SRUU_SEED_DEMO` | `true` en dev y qa; `false` en prod | Crea (o restablece) las cuentas demo del mock de la app: demo, laura y pedro |
| `SERVER_PORT` | `8085` | Puerto del API |
| `SRUU_STORAGE_TYPE` | `local` | Dónde se guardan las fotos: `local` (disco, servidas en `/media/**`) o `s3` |
| `SRUU_STORAGE_DIR` | `./data/media` | Carpeta del almacenamiento local |
| `SRUU_S3_ENDPOINT` / `SRUU_S3_BUCKET` / `SRUU_S3_ACCESS_KEY` / `SRUU_S3_SECRET_KEY` | `http://localhost:9000`, `sruu-images`, `sruu`, `sruu-secret` | Almacenamiento compatible con S3 (RustFS en `docker compose`) |
| `SRUU_S3_PUBLIC_URL` | `http://localhost:9000` | URL con la que la app descarga las fotos |

## Estructura
```
mx.edu.utez.sruu
├── auth/         # HU-01..03: registro, verificación por código, login/logout JWT
├── user/         # HU-04 perfil, roles y permisos (RBAC, HU-05) y su suspensión con motivo (HU-24/25)
├── account/      # HU-28..31 seguridad de la cuenta y saldo a favor (HU-40)
├── listing/      # HU-06..11, HU-27, HU-35: publicaciones, precios, galería y disponibilidad
├── rental/       # HU-12..17, HU-36..40: solicitud, aprobación, pago, QR firmado, historial
├── reception/    # HU-18..21: validación del QR y operaciones de Recepción
├── incident/     # HU-22/23: incidencias y su resolución
├── media/        # HU-09: subida, optimización y almacenamiento de fotos (local o S3)
├── audit/        # HU-26: bitácora de solo inserción con filtros
├── logging/      # requestId/usuario en el MDC, log de acceso y contexto de auditoría en la BD
├── category/ chat/ favorite/ notification/ review/ report/ admin/   # HU-32..52
├── common/       # Errores {code, message} y fechas
└── config/       # Seguridad, CORS, propiedades, reloj, datos demo
```
Contrato de la API: [`app/docs/auth-api.md`](../app/docs/auth-api.md) y
[`app/docs/api-rentas-recepcion.md`](../app/docs/api-rentas-recepcion.md).
