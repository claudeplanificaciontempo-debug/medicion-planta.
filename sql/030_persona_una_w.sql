-- Una persona trabaja en una sola W abierta a la vez.
-- Si la ponen en otra W, sale de la que tenía: esa W queda con las personas que siguen.
-- Si esa W se queda sin nadie y no tiene unidades, se anula (se inició por error o no se trabajó).
-- Si se queda sin nadie y ya tiene unidades, no se deja: primero hay que cerrarla.
create or replace function public.persona_una_w() returns trigger
language plpgsql security definer set search_path = public as $$
declare r bigint; n int; w text; u int;
begin
  for r in select rp.registro_id from registro_personas rp join registros g on g.id = rp.registro_id
           where rp.persona_id = new.persona_id and rp.registro_id <> new.registro_id and g.hora_fin is null and not g.anulado loop
    delete from registro_personas where registro_id = r and persona_id = new.persona_id;
    select count(*) into n from registro_personas where registro_id = r;
    if n > 0 then
      update registros set personas = n where id = r;
    else
      select coalesce((select sum(unidades) from registro_tallas where registro_id = r), 0) + coalesce(g.unidades, 0), coalesce(p.w, g.task_id)
        into u, w from registros g left join pedidos p on p.task_id = g.task_id where g.id = r;
      if u > 0 then
        raise exception 'La W % se queda sin personas y ya tiene unidades. Ciérrela primero con Marcar como hecho.', w;
      end if;
      update registros set personas = 0, anulado = true, anulado_por = auth.uid(),
        motivo_anulacion = 'Se quedó sin personas y sin unidades: pasaron a otra W' where id = r;
    end if;
  end loop;
  return new;
end $$;

drop trigger if exists registro_personas_una_w on public.registro_personas;
create trigger registro_personas_una_w before insert on public.registro_personas
for each row execute function public.persona_una_w();
