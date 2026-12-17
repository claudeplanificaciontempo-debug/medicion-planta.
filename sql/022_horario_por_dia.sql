-- 022: horario que cambia por día de la semana y por fechas sueltas (pedido del 17-dic: "puede cambiar por días, a veces no es fijo").
-- centro vacío = vale para toda la planta. dia: 1 lunes … 7 domingo. fecha: un día puntual (feriado, sábado extra, salida temprano).
-- Prioridad al calcular la jornada: fecha del centro > fecha de planta > día del centro > día de planta > horario del centro > horario general.
create table if not exists public.horario_dias (
  id bigint generated always as identity primary key,
  centro text references public.centros(nombre) on update cascade on delete cascade,
  dia smallint check (dia between 1 and 7),
  fecha date,
  hora_entrada text check (hora_entrada is null or hora_entrada ~ '^[0-2][0-9]:[0-5][0-9]$'),
  hora_salida text check (hora_salida is null or hora_salida ~ '^[0-2][0-9]:[0-5][0-9]$'),
  libre boolean not null default false,
  nota text,
  por uuid default auth.uid(),
  en timestamptz not null default now(),
  check ((dia is null) <> (fecha is null)),
  check (libre or (hora_entrada is not null and hora_salida is not null))
);
create unique index if not exists horario_dias_dia_u on public.horario_dias (coalesce(centro, ''), dia) where dia is not null;
create unique index if not exists horario_dias_fecha_u on public.horario_dias (coalesce(centro, ''), fecha) where fecha is not null;
alter table public.horario_dias enable row level security;
drop policy if exists horario_dias_ver on public.horario_dias;
create policy horario_dias_ver on public.horario_dias for select to authenticated using (mi_rol() <> 'ninguno');
drop policy if exists horario_dias_crear on public.horario_dias;
create policy horario_dias_crear on public.horario_dias for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists horario_dias_cambiar on public.horario_dias;
create policy horario_dias_cambiar on public.horario_dias for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero')) with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists horario_dias_borrar on public.horario_dias;
create policy horario_dias_borrar on public.horario_dias for delete to authenticated using (mi_rol() in ('admin','supervisor','ingeniero'));
