-- Ingeniería: base de operaciones por centro y SAM por referencia (solo administradora por ahora)
create table if not exists ing_operaciones (
  id bigserial primary key,
  grupo text not null,              -- grupo de SAM del centro: CORTE, CONFECCION, SERIGRAFIA, BORDADO...
  subproceso text,
  nombre text not null,
  minutos numeric check (minutos is null or minutos >= 0),
  maquina text,
  tipo text not null default 'operacion' check (tipo in ('operacion','puntadas')),
  orden integer not null default 0,
  activo boolean not null default true,
  actualizado timestamptz not null default now(),
  unique (grupo, nombre)
);
create table if not exists ing_referencias (
  referencia text primary key,
  nombre text,
  categoria text,
  notas text,
  por uuid default auth.uid(),
  actualizado timestamptz not null default now()
);
create table if not exists ing_ref_ops (
  id bigserial primary key,
  referencia text not null references ing_referencias(referencia) on delete cascade on update cascade,
  operacion_id bigint not null references ing_operaciones(id) on delete restrict,
  veces numeric not null default 1 check (veces > 0),
  puntadas numeric check (puntadas is null or puntadas >= 0),
  minutos numeric check (minutos is null or minutos >= 0),  -- si se pone, reemplaza el tiempo de la base para esta referencia
  unique (referencia, operacion_id)
);
create table if not exists ing_config (clave text primary key, valor numeric not null);
insert into ing_config values ('puntadas_por_minuto', 700) on conflict do nothing;

do $$ declare t text; begin
  foreach t in array array['ing_operaciones','ing_referencias','ing_ref_ops','ing_config'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists %I on %I', t||'_admin', t);
    execute format('create policy %I on %I for all to authenticated using (mi_rol() = ''admin'') with check (mi_rol() = ''admin'')', t||'_admin', t);
  end loop;
end $$;

-- Operaciones que ella nombró (17-dic) y las técnicas de estampado que traen los pedidos; los tiempos los pone ella
insert into ing_operaciones (grupo, subproceso, nombre, orden) values
 ('CORTE','Corte','Tender',1),('CORTE','Corte','Cortar',2),('CORTE','Corte','Empaquetar tallas',3),
 ('CONFECCION',null,'Cuello',1),('CONFECCION',null,'Tirilla',2),
 ('SERIGRAFIA','Técnicas','TEXTIL',1),('SERIGRAFIA','Técnicas','ALTA DENSIDAD',2),('SERIGRAFIA','Técnicas','3D',3),('SERIGRAFIA','Técnicas','GEL',4),
 ('SERIGRAFIA','Técnicas','FOIL',5),('SERIGRAFIA','Técnicas','SHIMMER',6),('SERIGRAFIA','Técnicas','FLOCK',7),('SERIGRAFIA','Técnicas','REFLECTIVO',8),
 ('SERIGRAFIA','Técnicas','EMBOSSING',9),('SERIGRAFIA','Técnicas','ESCARCHA',10),('SERIGRAFIA','Técnicas','CAVIAR',11)
on conflict do nothing;
insert into ing_operaciones (grupo, subproceso, nombre, tipo, orden) values ('BORDADO','Bordado','Bordar (según puntadas)','puntadas',1) on conflict do nothing;
