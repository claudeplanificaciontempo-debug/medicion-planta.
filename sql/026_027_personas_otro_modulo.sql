-- 026: la jefa ve las personas activas de todos los módulos (para sumar a alguien de otro módulo a una W)
drop policy if exists personas_ver on public.personas;
create policy personas_ver on public.personas for select to authenticated using (
  mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo')
  or (mi_rol() = 'jefa' and (centro = mi_modulo() or activo))
);
-- 027: quiénes están trabajando ahora en alguna W abierta (cualquier módulo)
create or replace function public.personas_ocupadas()
returns table(persona_id bigint, centro text, task_id text)
language sql stable security definer set search_path = public as $$
  select rp.persona_id, r.centro, r.task_id
  from registro_personas rp join registros r on r.id = rp.registro_id
  where r.hora_fin is null and not r.anulado and mi_rol() is not null and mi_rol() <> 'ninguno' and mi_rol() <> 'pendiente'
$$;
revoke all on function public.personas_ocupadas() from public, anon;
grant execute on function public.personas_ocupadas() to authenticated;
-- El cambio de módulo de una persona (personas_cambiar) ya era solo admin, supervisor e ingeniero.
