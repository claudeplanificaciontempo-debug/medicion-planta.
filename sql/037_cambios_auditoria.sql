-- Registro de cambios: quién, cuándo y por qué (SAM cambiado, operación borrada)
create table if not exists public.cambios (
  id bigint generated always as identity primary key,
  tipo text not null,
  clave text,
  antes text,
  despues text,
  motivo text,
  por uuid default auth.uid(),
  por_nombre text,
  en timestamptz not null default now()
);
create index if not exists cambios_tipo_clave on public.cambios (tipo, clave);
alter table public.cambios enable row level security;
drop policy if exists cambios_crear on public.cambios;
create policy cambios_crear on public.cambios for insert to authenticated with check (por = auth.uid());
drop policy if exists cambios_ver on public.cambios;
create policy cambios_ver on public.cambios for select to authenticated using (public.mi_rol() = any (array['admin','gerencia','supervisor','ingeniero']));
