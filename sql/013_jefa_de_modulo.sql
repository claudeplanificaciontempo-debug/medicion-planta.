-- Jefa de módulo: corre tiempos de su módulo (asistencia, inicio, pausas, fin por talla).
-- Ingenieros (rol supervisor): personas por módulo, ausentismo, corte real por talla. Horario de planta.
alter table public.perfiles drop constraint if exists perfiles_rol_check;
alter table public.perfiles add constraint perfiles_rol_check check (rol in ('admin','gerencia','supervisor','operativo','jefa','pendiente'));
alter table public.perfiles add column if not exists modulo text;

create or replace function public.mi_modulo() returns text language sql stable security definer set search_path = public as $$
  select modulo from public.perfiles where id = auth.uid() and activo
$$;

-- lectura para la jefa
drop policy if exists pedidos_ver on public.pedidos;
create policy pedidos_ver on public.pedidos for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));
drop policy if exists centros_ver on public.centros;
create policy centros_ver on public.centros for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));
drop policy if exists sam_ver on public.sam;
create policy sam_ver on public.sam for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));
drop policy if exists plan_ver on public.plan;
create policy plan_ver on public.plan for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));
drop policy if exists fotos_ver on storage.objects;
create policy fotos_ver on storage.objects for select to authenticated using (bucket_id = 'fotos' and mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));

-- registros: la jefa solo los de su módulo
drop policy if exists registros_ver on public.registros;
create policy registros_ver on public.registros for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists registros_crear on public.registros;
create policy registros_crear on public.registros for insert to authenticated with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists registros_cambiar on public.registros;
create policy registros_cambiar on public.registros for update to authenticated using (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));

-- los tiempos abiertos (sin hora de fin) no entran a reportes
create or replace view public.v_registros with (security_invoker = true) as
 SELECT r.id, r.task_id, r.centro, r.fecha, r.hora_inicio, r.hora_fin, r.minutos_pausa, r.personas, r.unidades,
    r.minutos_perdidos, r.motivo_perdida, r.minutos_ausentismo, r.notas, r.sam_usado, r.anulado, r.motivo_anulacion,
    r.anulado_por, r.por, r.creado, p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria, p.categoria_padre,
    c.grupo_sam, c.es_modulo, COALESCE(r.sam_usado, s.sam) AS sam,
    GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_trabajados,
    r.personas * GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_disponibles,
    r.unidades::numeric * COALESCE(r.sam_usado, s.sam) AS minutos_producidos,
    r.termino, p.foto_path
   FROM registros r
     JOIN pedidos p ON p.task_id = r.task_id
     LEFT JOIN centros c ON c.nombre = r.centro
     LEFT JOIN sam s ON s.estilo = p.estilo AND s.centro = COALESCE(c.grupo_sam, r.centro)
  WHERE NOT r.anulado AND r.hora_fin IS NOT NULL;

-- personas de cada módulo
create table if not exists public.personas (
  id bigserial primary key, nombre text not null, centro text not null, activo boolean not null default true,
  creado timestamptz not null default now()
);
alter table public.personas enable row level security;
create policy personas_ver on public.personas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy personas_crear on public.personas for insert to authenticated with check (mi_rol() in ('admin','supervisor'));
create policy personas_cambiar on public.personas for update to authenticated using (mi_rol() in ('admin','supervisor')) with check (mi_rol() in ('admin','supervisor'));
create policy personas_borrar on public.personas for delete to authenticated using (mi_rol() = 'admin');

-- asistencia del día (la jefa marca quién está)
create table if not exists public.asistencia (
  fecha date not null, persona_id bigint not null references public.personas(id) on delete cascade,
  centro text not null, presente boolean not null, por uuid default auth.uid(), en timestamptz not null default now(),
  primary key (fecha, persona_id)
);
alter table public.asistencia enable row level security;
create policy asistencia_ver on public.asistencia for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy asistencia_crear on public.asistencia for insert to authenticated with check (mi_rol() in ('admin','supervisor') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy asistencia_cambiar on public.asistencia for update to authenticated using (mi_rol() in ('admin','supervisor') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor') or (mi_rol() = 'jefa' and centro = mi_modulo()));

-- ausentismo: salidas y retornos, solo ingenieros (supervisor) y administradora
create table if not exists public.ausencias (
  id bigserial primary key, fecha date not null, centro text not null,
  persona_id bigint not null references public.personas(id) on delete cascade,
  sale time not null, vuelve time, motivo text not null, nota text,
  por uuid default auth.uid(), en timestamptz not null default now(),
  check (vuelve is null or vuelve > sale)
);
alter table public.ausencias enable row level security;
create policy ausencias_ver on public.ausencias for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy ausencias_crear on public.ausencias for insert to authenticated with check (mi_rol() in ('admin','supervisor'));
create policy ausencias_cambiar on public.ausencias for update to authenticated using (mi_rol() in ('admin','supervisor')) with check (mi_rol() in ('admin','supervisor'));
create policy ausencias_borrar on public.ausencias for delete to authenticated using (mi_rol() in ('admin','supervisor'));
create trigger historial_ausencias after insert or update or delete on public.ausencias for each row execute function public.anotar_historial();

-- pausas de cada tiempo
create table if not exists public.pausas (
  id bigserial primary key, registro_id bigint not null references public.registros(id) on delete cascade,
  inicio timestamptz not null, fin timestamptz, motivo text not null, check (fin is null or fin > inicio)
);
alter table public.pausas enable row level security;
create policy pausas_ver on public.pausas for select to authenticated using (exists (select 1 from public.registros r where r.id = registro_id));
create policy pausas_crear on public.pausas for insert to authenticated with check (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
create policy pausas_cambiar on public.pausas for update to authenticated using (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));

-- unidades por talla de cada tiempo
create table if not exists public.registro_tallas (
  registro_id bigint not null references public.registros(id) on delete cascade, talla text not null,
  unidades integer not null check (unidades >= 0), primary key (registro_id, talla)
);
alter table public.registro_tallas enable row level security;
create policy rtallas_ver on public.registro_tallas for select to authenticated using (exists (select 1 from public.registros r where r.id = registro_id));
create policy rtallas_crear on public.registro_tallas for insert to authenticated with check (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
create policy rtallas_cambiar on public.registro_tallas for update to authenticated using (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));

-- tallas del pedido: lo pedido (archivo de tareas) y lo cortado (lo valida el ingeniero)
create table if not exists public.pedido_tallas (
  task_id text not null references public.pedidos(task_id) on delete cascade, talla text not null,
  orden integer not null default 0, pedido integer check (pedido >= 0), cortado integer check (cortado >= 0),
  validado_por uuid, validado_en timestamptz, primary key (task_id, talla)
);
alter table public.pedido_tallas enable row level security;
create policy ptallas_ver on public.pedido_tallas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','operativo','jefa'));
create policy ptallas_crear on public.pedido_tallas for insert to authenticated with check (mi_rol() in ('admin','supervisor'));
create policy ptallas_cambiar on public.pedido_tallas for update to authenticated using (mi_rol() in ('admin','supervisor')) with check (mi_rol() in ('admin','supervisor'));
create policy ptallas_borrar on public.pedido_tallas for delete to authenticated using (mi_rol() in ('admin','supervisor'));

-- horario de planta
create table if not exists public.config (clave text primary key, valor text not null);
alter table public.config enable row level security;
create policy config_ver on public.config for select to authenticated using (true);
create policy config_crear on public.config for insert to authenticated with check (mi_rol() = 'admin');
create policy config_cambiar on public.config for update to authenticated using (mi_rol() = 'admin') with check (mi_rol() = 'admin');
insert into public.config values ('jornada_inicio','07:50'), ('jornada_fin','16:20') on conflict do nothing;

-- crear usuarios con ID y PIN: operario o jefa de módulo
drop function if exists public.crear_operario(text, text, text);
create or replace function public.crear_operario(p_codigo text, p_pin text, p_nombre text, p_rol text default 'operativo', p_modulo text default null)
 returns uuid language plpgsql security definer set search_path to 'public', 'extensions' as $function$
declare v_id uuid := gen_random_uuid(); v_cod text := lower(trim(p_codigo)); v_email text;
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede crear usuarios'; end if;
  if p_rol not in ('operativo','jefa') then raise exception 'Permiso no válido'; end if;
  if p_rol = 'jefa' and not exists (select 1 from public.centros where nombre = p_modulo and es_modulo) then raise exception 'Escoge el módulo de la jefa'; end if;
  if v_cod !~ '^[a-z0-9._-]{1,30}$' then raise exception 'El ID solo puede tener letras, números, punto, guion o guion bajo (máximo 30)'; end if;
  if coalesce(p_pin,'') !~ '^[0-9]{6}$' then raise exception 'El PIN debe tener 6 números'; end if;
  v_email := v_cod || '@operario.planta.local';
  if exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'Ya existe un usuario con ese ID'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
    crypt(p_pin, gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('nombre', p_nombre), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text, 'email',
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true), null, now(), now());
  update public.perfiles set nombre = coalesce(nullif(trim(p_nombre),''), nombre), rol = p_rol,
    modulo = case when p_rol = 'jefa' then p_modulo end, activo = true where id = v_id;
  return v_id;
end $function$;

-- 014: un tiempo abierto no tiene hora de fin todavía
alter table public.registros alter column hora_fin drop not null;
create index if not exists registros_abiertos on public.registros (centro) where hora_fin is null and not anulado;
