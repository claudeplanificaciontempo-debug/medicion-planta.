-- Quiénes trabajan en cada tiempo (los escoge la jefa al iniciar)
create table if not exists public.registro_personas (
  registro_id bigint not null references public.registros(id) on delete cascade,
  persona_id bigint not null references public.personas(id) on delete cascade,
  primary key (registro_id, persona_id)
);
alter table public.registro_personas enable row level security;
drop policy if exists rpers_ver on public.registro_personas;
create policy rpers_ver on public.registro_personas for select to authenticated using (exists (select 1 from public.registros r where r.id = registro_id));
drop policy if exists rpers_crear on public.registro_personas;
create policy rpers_crear on public.registro_personas for insert to authenticated with check (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
drop policy if exists rpers_borrar on public.registro_personas;
create policy rpers_borrar on public.registro_personas for delete to authenticated using (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));

-- Volver a abrir un tiempo cerrado: todos menos la jefa de módulo
create or replace function public.no_reabrir_jefa() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.hora_fin is not null and new.hora_fin is null and coalesce(mi_rol(), '') = 'jefa' then
    raise exception 'Solo los ingenieros, supervisión o administración pueden volver a abrir un tiempo cerrado.';
  end if;
  return new;
end $$;
drop trigger if exists registros_no_reabrir_jefa on public.registros;
create trigger registros_no_reabrir_jefa before update on public.registros for each row execute function public.no_reabrir_jefa();
