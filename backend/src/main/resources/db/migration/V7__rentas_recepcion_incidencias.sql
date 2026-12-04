-- HU-11 a HU-26: ciclo completo de la renta (aprobación, pago, QR firmado por
-- fase), Recepción, incidencias e historial de estados. Los precios e imágenes
-- de las publicaciones viven en V6. Las columnas nuevas son opcionales para no
-- romper los registros existentes.

-- HU-13 a HU-21, HU-38: datos de la solicitud, pago y QR por fase.
alter table rentals
  add column period varchar(10),
  add column start_at timestamptz,
  add column unit_price numeric(10,2),
  add column rejection_reason varchar(500),
  add column payment_reference varchar(40),
  add column paid_at timestamptz,
  add column qr_signature varchar(64),
  add column qr_expires_at timestamptz,
  add column qr_used_at timestamptz,
  add column return_qr_token uuid,
  add column return_qr_signature varchar(64),
  add column return_qr_expires_at timestamptz,
  add column return_qr_used_at timestamptz,
  add column received_by uuid references users (id) on delete set null,
  add column received_at timestamptz,
  add column received_condition varchar(500),
  add column delivered_at timestamptz,
  add column return_condition varchar(500);
create index ix_rentals_listing_period on rentals (listing_id, start_at, due_at);
create index ix_rentals_owner_status on rentals (owner_id, status);
create unique index ux_rentals_qr_token on rentals (qr_token) where qr_token is not null;
create unique index ux_rentals_return_qr_token on rentals (return_qr_token)
  where return_qr_token is not null;

-- HU-14, HU-20, HU-21, HU-23: historial de cambios de estado de la renta.
create table rental_events (
  id uuid primary key,
  seq bigint generated always as identity,
  rental_id uuid not null references rentals (id) on delete cascade,
  status varchar(30) not null,
  actor_id uuid references users (id) on delete set null,
  actor_name varchar(120) not null,
  note varchar(500),
  created_at timestamptz not null);
create index ix_rental_events_rental on rental_events (rental_id, seq);

-- HU-22 y HU-23: detalle, evidencia y resolución de la incidencia.
alter table incidents
  add column type varchar(20),
  add column description varchar(1000),
  add column reported_by uuid references users (id) on delete set null,
  add column reporter_name varchar(120),
  add column resolution varchar(1000),
  add column resolved_by uuid references users (id) on delete set null,
  add column resolved_at timestamptz,
  add column updated_at timestamptz;
create index ix_incidents_rental on incidents (rental_id);
