-- Las jefas de módulo pueden leer las hojas de operaciones (para ver el balanceo de la W que corre en su módulo)
do $$ declare t text; begin
  foreach t in array array['ing_operaciones','ing_referencias','ing_ref_ops','ing_config'] loop
    execute format('drop policy if exists %I on public.%I', t || '_leer', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.mi_rol() = any (array[''admin'',''gerencia'',''supervisor'',''ingeniero'',''jefa'']))', t || '_leer', t);
  end loop;
end $$;
