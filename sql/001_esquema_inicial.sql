-- Perfiles y roles
create table public.perfiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  nombre text,
  rol text not null default 'pendiente' check (rol in ('admin','gerencia','operativo','pendiente')),
  activo boolean not null default true,
  creado timestamptz not null default now()
);

create or replace function public.mi_rol() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select rol from public.perfiles where id = auth.uid() and activo), 'ninguno')
$$;

create or replace function public.nuevo_perfil() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.perfiles(id, email, nombre) values (new.id, new.email, split_part(new.email,'@',1))
  on conflict (id) do nothing;
  return new;
end $$;
create trigger t_nuevo_perfil after insert on auth.users for each row execute function public.nuevo_perfil();

-- Registro de cargas de archivos
create table public.cargas (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('tareas','ots','sam','plan','fotos')),
  archivo text,
  filas int, nuevas int, actualizadas int, omitidas int,
  detalle jsonb,
  por uuid default auth.uid(),
  en timestamptz not null default now()
);

-- Centros
create table public.centros (
  id bigint generated always as identity primary key,
  nombre text not null unique,
  tipo text not null default 'otro' check (tipo in ('corte','confeccion','empaque','acabado','estampado','bordado','bodega','maquila','otro')),
  es_modulo boolean not null default false,
  medir boolean not null default true,
  orden int default 100,
  activo boolean not null default true
);

-- Pedidos = tareas de Odoo (llave: ID de tarea)
create table public.pedidos (
  task_id text primary key,
  w text,
  cliente text,
  fecha_entrega date,
  mes text,
  oc text,
  estilo text,
  nombre text,
  categoria_padre text,
  categoria text,
  color text,
  estado text,
  etapa text,
  puntadas numeric,
  departamento text,
  tecnica text,
  cantidad numeric,
  produccion_total numeric,
  pvp numeric,
  total numeric,
  foto_path text,
  carga_id bigint references public.cargas(id),
  actualizado timestamptz not null default now()
);
create index on public.pedidos (w);
create index on public.pedidos (estilo);

-- Órdenes de trabajo de Odoo (se enlazan por W; cada carga reemplaza las de esa W)
create table public.ots (
  id bigint generated always as identity primary key,
  w text not null,
  centro text not null,
  duracion_real numeric,
  estado_duracion text,
  fecha_inicio timestamptz,
  fecha_fin timestamptz,
  empleados numeric,
  puntadas numeric,
  operacion text,
  cantidad numeric,
  produccion_total numeric,
  carga_id bigint references public.cargas(id)
);
create index on public.ots (w);

-- Ruta corregida del pedido
create table public.rutas (
  id bigint generated always as identity primary key,
  task_id text not null references public.pedidos(task_id) on delete cascade,
  centro text not null,
  orden int not null default 100,
  origen text not null default 'manual' check (origen in ('odoo','manual')),
  anulado boolean not null default false,
  unique (task_id, centro)
);

-- SAM por estilo y centro
create table public.sam (
  estilo text not null,
  centro text not null,
  sam numeric not null check (sam > 0),
  nota text,
  por uuid default auth.uid(),
  actualizado timestamptz not null default now(),
  primary key (estilo, centro)
);

-- Registro de producción en planta
create table public.registros (
  id bigint generated always as identity primary key,
  task_id text not null references public.pedidos(task_id),
  centro text not null,
  fecha date not null,
  hora_inicio time not null,
  hora_fin time not null,
  minutos_pausa int not null default 0 check (minutos_pausa >= 0),
  personas numeric not null check (personas > 0),
  unidades int not null check (unidades >= 0),
  minutos_perdidos int not null default 0 check (minutos_perdidos >= 0),
  motivo_perdida text,
  notas text,
  sam_usado numeric,
  anulado boolean not null default false,
  motivo_anulacion text,
  anulado_por uuid,
  por uuid default auth.uid(),
  creado timestamptz not null default now(),
  check (hora_fin > hora_inicio)
);
create index on public.registros (fecha);
create index on public.registros (task_id);

-- Plan (para eficacia)
create table public.plan (
  id bigint generated always as identity primary key,
  fecha date not null,
  centro text not null,
  task_id text,
  estilo text,
  unidades int not null check (unidades >= 0),
  carga_id bigint references public.cargas(id)
);
create index on public.plan (fecha);

-- Historial de cambios
create table public.historial (
  id bigint generated always as identity primary key,
  tabla text not null,
  fila text,
  accion text not null,
  antes jsonb,
  despues jsonb,
  por uuid default auth.uid(),
  en timestamptz not null default now()
);

create or replace function public.anotar_historial() returns trigger
language plpgsql security definer set search_path = public as $$
declare j jsonb;
begin
  j := case when tg_op='DELETE' then to_jsonb(old) else to_jsonb(new) end;
  insert into public.historial(tabla, fila, accion, antes, despues)
  values (tg_table_name,
          coalesce(j->>'id', j->>'task_id', (j->>'estilo')||'|'||(j->>'centro')),
          tg_op,
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('UPDATE','INSERT') then to_jsonb(new) end);
  return null;
end $$;

create trigger h_registros after insert or update or delete on public.registros for each row execute function public.anotar_historial();
create trigger h_sam after insert or update or delete on public.sam for each row execute function public.anotar_historial();
create trigger h_rutas after insert or update or delete on public.rutas for each row execute function public.anotar_historial();
create trigger h_centros after insert or update or delete on public.centros for each row execute function public.anotar_historial();
create trigger h_perfiles after update or delete on public.perfiles for each row execute function public.anotar_historial();

-- Permisos (RLS)
alter table public.perfiles enable row level security;
alter table public.cargas enable row level security;
alter table public.centros enable row level security;
alter table public.pedidos enable row level security;
alter table public.ots enable row level security;
alter table public.rutas enable row level security;
alter table public.sam enable row level security;
alter table public.registros enable row level security;
alter table public.plan enable row level security;
alter table public.historial enable row level security;

create policy perfiles_ver on public.perfiles for select to authenticated
  using (id = auth.uid() or public.mi_rol() = 'admin');
create policy perfiles_admin on public.perfiles for update to authenticated
  using (public.mi_rol() = 'admin') with check (public.mi_rol() = 'admin');

do $$
declare t text;
begin
  foreach t in array array['cargas','centros','pedidos','ots','rutas','sam','registros','plan','historial'] loop
    execute format('create policy %I on public.%I for select to authenticated using (public.mi_rol() in (''admin'',''gerencia'',''operativo''))', t||'_ver', t);
  end loop;
  foreach t in array array['cargas','centros','pedidos','ots','rutas','sam','registros','plan'] loop
    execute format('create policy %I on public.%I for insert to authenticated with check (public.mi_rol() in (''admin'',''operativo''))', t||'_crear', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.mi_rol() in (''admin'',''operativo'')) with check (public.mi_rol() in (''admin'',''operativo''))', t||'_cambiar', t);
    execute format('create policy %I on public.%I for delete to authenticated using (public.mi_rol() = ''admin'')', t||'_borrar', t);
  end loop;
end $$;

-- Reemplazo de OT por W (operativo también, solo por esta función)
create or replace function public.reemplazar_ots(p_ws text[]) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.mi_rol() not in ('admin','operativo') then raise exception 'sin permiso'; end if;
  delete from public.ots where w = any(p_ws);
end $$;

create or replace function public.reemplazar_plan(p_fechas date[]) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.mi_rol() not in ('admin','operativo') then raise exception 'sin permiso'; end if;
  delete from public.plan where fecha = any(p_fechas);
end $$;

-- Vista de cálculo por registro
create or replace view public.v_registros with (security_invoker = true) as
select r.*,
  p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria,
  coalesce(r.sam_usado, s.sam) as sam,
  greatest(extract(epoch from (r.hora_fin - r.hora_inicio))/60 - r.minutos_pausa, 0) as minutos_trabajados,
  r.personas * greatest(extract(epoch from (r.hora_fin - r.hora_inicio))/60 - r.minutos_pausa, 0) as minutos_disponibles,
  r.unidades * coalesce(r.sam_usado, s.sam) as minutos_producidos
from public.registros r
join public.pedidos p on p.task_id = r.task_id
left join public.sam s on s.estilo = p.estilo and s.centro = r.centro
where not r.anulado;

revoke execute on function public.reemplazar_ots(text[]) from anon, public;
revoke execute on function public.reemplazar_plan(date[]) from anon, public;
grant execute on function public.reemplazar_ots(text[]) to authenticated;
grant execute on function public.reemplazar_plan(date[]) to authenticated;
revoke execute on function public.nuevo_perfil() from anon, public, authenticated;
revoke execute on function public.anotar_historial() from anon, public, authenticated;
