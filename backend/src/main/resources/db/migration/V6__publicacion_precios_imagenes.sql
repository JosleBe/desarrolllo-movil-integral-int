-- HU-06 a HU-09: precios por periodo e imágenes de las publicaciones.

create table listing_prices (
  listing_id uuid not null references listings (id) on delete cascade,
  period varchar(10) not null,
  amount numeric(10,2) not null,
  primary key (listing_id, period));

create table listing_images (
  listing_id uuid not null references listings (id) on delete cascade,
  position integer not null,
  image_url varchar(1000) not null,
  primary key (listing_id, position));

insert into listing_prices (listing_id, period, amount)
select id, 'DAY', min_price
from listings
where not exists (
  select 1 from listing_prices p where p.listing_id = listings.id
);
