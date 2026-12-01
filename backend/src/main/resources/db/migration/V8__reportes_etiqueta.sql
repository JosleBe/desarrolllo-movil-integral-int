-- HU-46: descripción legible del objeto reportado para la cola de moderación.
alter table reports add column target_label varchar(200);
