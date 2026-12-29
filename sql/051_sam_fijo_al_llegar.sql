-- Estado: escrito el 29-dic; se aplica en Supabase cuando Planificación lo apruebe.
-- Tiempos que se cerraron sin SAM: cuando el SAM llega por primera vez, queda fijo en esos días.
-- Así un cambio posterior del SAM ya no mueve días pasados (pedido de Planificación: lo de días cerrados no cambia).
create or replace function public.fijar_sam_pendiente() returns trigger language plpgsql security definer set search_path to 'public' as $f$
begin
  if new.sam is null then return null; end if;
  update registros r set sam_usado = new.sam
  from pedidos p, centros c
  where p.task_id = r.task_id and c.nombre = r.centro and p.estilo = new.estilo and coalesce(c.grupo_sam, r.centro) = new.centro
    and not r.anulado and r.hora_fin is not null and r.sam_usado is null
    and (tg_op = 'INSERT' or old.sam is null);
  return null;
end $f$;
drop trigger if exists sam_fijar_pendientes on sam;
create trigger sam_fijar_pendientes after insert or update of sam on sam for each row execute function fijar_sam_pendiente();
