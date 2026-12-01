# API de publicaciones, rentas, Recepción e incidencias

Base: `http://<host>:8080/api`. Todas las rutas exigen `Authorization: Bearer <JWT>`.
Los errores usan `{"code": "...", "message": "..."}`. Fechas en ISO-8601 UTC
(`2026-11-03T16:00:00Z`).

## Publicaciones (HU-05 a HU-11, HU-39)

| Método y ruta | Quién | Descripción |
|---|---|---|
| `GET /listings?q&category&minPrice&maxPrice&period&available&from&to` | Todos | Catálogo activo. `available` del resultado considera las rentas pagadas en el lapso `from`–`to` (por omisión, ahora). Con `available=true` solo devuelve lo libre. |
| `GET /listings/{id}?from&to` | Todos | Detalle con `prices`, `imageUrls`, `lateFee` y disponibilidad. Una pausada solo la ve su dueño. |
| `GET /listings/{id}/availability?from&to` | Todos | `{"available": true|false}` para esas fechas. |
| `GET /listings/mine` | Vendedor | Publicaciones propias activas y pausadas. |
| `POST /listings` | Vendedor | Crea. Cuerpo: `title`, `description`, `category` (slug o nombre), `condition`, `prices: [{period: HOUR|DAY|WEEK, amount}]`, `imageUrls` (≤ 10), `lateFee` (opcional, ≥ 0). |
| `PATCH /listings/{id}` | Dueño | Edita con el mismo cuerpo. Quitar imágenes = enviar la lista sin ellas. |
| `PATCH /listings/{id}/status` | Dueño | `{"status": "ACTIVE"|"PAUSED"}`. Pausar rechaza las solicitudes sin pagar y avisa al Rentador. Una pausa por moderación no la levanta el dueño (`LISTING_MODERATED`). |
| `DELETE /listings/{id}` | Dueño | 409 `LISTING_HAS_ACTIVE_RENTALS` si hay solicitudes o rentas abiertas. |

Errores de permiso: `SELLER_PERMISSION_REQUIRED`/`FORBIDDEN`, `NOT_LISTING_OWNER`.

### Fotos (HU-09, RNF-06)

| Método y ruta | Quién | Descripción |
|---|---|---|
| `POST /uploads/images` (multipart, campo `file`) | Vendedor | JPEG o PNG hasta 10 MB. El servidor reduce el lado mayor a 1600 px, recomprime como JPEG (sin metadatos) y responde `{url, key, width, height, bytes}`. La publicación guarda esa `url` en `imageUrls`. |
| `GET /media/{key}` | Público | Sirve la imagen cuando el almacenamiento es local. Con S3/RustFS la `url` apunta directo al bucket público. |

La app sube automáticamente las fotos locales elegidas en el formulario antes de crear o editar la publicación.

## Rentas (HU-12 a HU-16, HU-36 a HU-40)

Estados: `PENDING_APPROVAL → APPROVED → PAID → CONFIRMED → IN_RECEPTION →
DELIVERED → ON_RENT → RETURNED → COMPLETED`, más `REJECTED`, `CANCELLED` e
`INCIDENT`.

| Método y ruta | Quién | Descripción |
|---|---|---|
| `POST /rentals` | Rentador | `{"listingId","period","startAt","endAt"}` → 201 `PENDING_APPROVAL`; monto = precio del periodo × unidades. Errores: `RENTER_PERMISSION_REQUIRED`, `DATE_OVERLAP`, `OWN_LISTING`, `PERIOD_NOT_OFFERED`, `INVALID_DATE_RANGE`. |
| `POST /rentals/{id}/approve` | Vendedor dueño | → `APPROVED` y aviso `APPROVED`. |
| `POST /rentals/{id}/reject` | Vendedor dueño | `{"reason"?}` → `REJECTED` y aviso con el motivo. |
| `POST /rentals/{id}/cancel` | Rentador | Solo sin pagar → `CANCELLED`; libera el lapso. |
| `POST /rentals/{id}/pay` | Rentador | `{"useBalance": bool, "simulateFailure"?: bool}`. Exige `APPROVED` (`APPROVAL_REQUIRED`). Falla simulada: 402 `PAYMENT_FAILED`, la renta sigue aprobada. Éxito: `PAID → CONFIRMED`, `paymentReference` y boleto QR. |
| `GET /rentals/{id}/ticket` | Rentador | `{phase: PICKUP|RETURN, payload, expiresAt, state: VALID|USED|EXPIRED}`. 404 `TICKET_NOT_AVAILABLE` antes del pago. |
| `POST /rentals/{id}/cancel-by-seller` | Vendedor dueño | `{"reason"}`. Solo pagada y antes de la entrega: acredita saldo e invalida el QR. |
| `GET /rentals/{id}` | Partes, Recepción, Admin | Detalle con `history` (estado, quién, nota, fecha). |
| `GET /rentals/mine` | Rentador | Sus rentas. |
| `GET /rentals/received?status=` | Vendedor | Rentas de sus artículos, filtrables por estado. |
| `GET /rentals/payments` | Rentador | Historial de pagos (fecha, monto, referencia, estado). |
| `GET /rentals/earnings?period=WEEK|MONTH|YEAR|ALL&listingId=` | Vendedor | Total, desglose por artículo y puntos por día; excluye canceladas. |
| `GET /admin/rentals` | Admin y Recepción | Todas las rentas (métricas, cola de Recepción). |

### Pasarela de pagos (HU-14)

`RentalService` cobra a través de la interfaz `PaymentGateway`. La implementación
incluida (`SimulatedPaymentGateway`) acepta el cobro y emite una referencia
`PAY-…`, o lo rechaza si la petición trae `simulateFailure: true`. Para usar una
pasarela real (Stripe, Conekta, Mercado Pago) basta registrar otra implementación
como bean `@Primary`; el flujo de la renta no cambia.

### Boleto QR (HU-15, HU-17)

`SRUU|<token>|<PICKUP|RETURN>|<firma>`: la firma es HMAC-SHA256 de
`token|fase` con la clave del servidor. El QR de entrega vence al terminar la
renta y se consume al entregar; entonces se emite el de devolución, válido
hasta 7 días después del vencimiento y de un solo uso.

## Recepción (HU-18 a HU-21) · exige el rol de Recepción

| Método y ruta | Descripción |
|---|---|
| `GET /reception/queue` | Rentas `CONFIRMED`, `IN_RECEPTION`, `ON_RENT` y `RETURNED`. |
| `POST /reception/qr/validate` | `{"payload"}` → artículo, Rentador, Vendedor, fase y `latencyMillis`. Rechazos (422): `QR_MALFORMED`, `QR_BAD_SIGNATURE`, `QR_WRONG_PHASE`, `QR_EXPIRED`, `QR_ALREADY_USED`; 404 `QR_NOT_FOUND`. |
| `POST /reception/rentals/{id}/receive` | `{"condition"}`: `CONFIRMED → IN_RECEPTION` con quién, cuándo y estado. |
| `POST /reception/rentals/{id}/deliver` | `{"payload"}` del QR de entrega de esa renta: `IN_RECEPTION → DELIVERED → ON_RENT`. Sin QR válido no hay entrega (`QR_OTHER_RENTAL` si es de otra renta). |
| `POST /reception/rentals/{id}/return` | `{"payload"?, "condition"?, "returnedAt"?}`: `ON_RENT → RETURNED` con cargo por retraso (días naturales × `lateFee`). |
| `POST /reception/rentals/{id}/return-to-seller` | `RETURNED → COMPLETED` y aviso al Vendedor. |

`POST /rentals/{id}/return` sigue disponible y equivale a `/reception/.../return`.

## Incidencias (HU-22, HU-23)

| Método y ruta | Quién | Descripción |
|---|---|---|
| `POST /rentals/{id}/incidents` | Partes o Recepción | `{"type": DAMAGE|DELAY|MISSING|NOT_DELIVERED, "description"}` → la renta pasa a `INCIDENT`; avisos a ambas partes y a los Administradores. |
| `GET /admin/incidents?status=OPEN|IN_REVIEW|RESOLVED` | Admin | Listado. |
| `GET /admin/incidents/{id}` | Admin | Detalle con la renta y su historial. |
| `PATCH /admin/incidents/{id}` | Admin | `{"status": "IN_REVIEW"|"RESOLVED", "resolution"}`; resolver exige `resolution`. |

## Reseñas y reportes (HU-43 a HU-46)

- `POST /reviews` `{rentalId, rating, comment}`; `POST /reviews/{id}/reply` `{body}`.
- `GET /users/{id}/reviews`, `GET /listings/{id}/reviews`, `GET /rentals/{id}/review` (404 si aún no hay). Cada reseña trae `reviewerId`, `sellerId`, `sellerName`, `listingId`, `listingTitle`, `reply` y `repliedAt`.
- `POST /reports` `{type: ACCOUNT|PUBLICATION|MESSAGE, targetId, targetLabel?, reason}`; la cola `GET /admin/reports` incluye `targetLabel` y `reporterName`.

## Administración (HU-24 a HU-26)

- `PATCH /admin/users/{id}/permissions` `{"permission": "RENTER"|"SELLER", "active", "reason"}`: el motivo es obligatorio al suspender y al reactivar; queda en la bitácora y el usuario recibe el aviso.
- `GET /admin/audit?action&actor&from&to` (`from`/`to` en `yyyy-MM-dd`): filtros combinables. La bitácora es de solo inserción.
