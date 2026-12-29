-- Cuándo se anotaron por última vez las unidades de cada tiempo abierto (para pedir el avance cada hora).
create or replace function public.ultimo_avance(p_ids bigint[])
 returns table (registro_id bigint, en timestamptz, unidades int)
 language sql stable security definer set search_path to 'public' as $f$
  select h.fila::bigint, max(h.en), (array_agg((h.despues->>'unidades')::int order by h.en desc))[1]
  from historial h
  where h.tabla = 'registros' and h.accion = 'UPDATE' and h.fila = any (select x::text from unnest(p_ids) x)
    and (h.antes->>'unidades') is distinct from (h.despues->>'unidades')
  group by h.fila;
$f$;
grant execute on function public.ultimo_avance(bigint[]) to authenticated;
