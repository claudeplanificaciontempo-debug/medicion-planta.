-- 054: Pulido (y otros centros que se miden por persona). Pedido de Planificación, 29-dic.
-- La supervisora abre a cada persona con su hora de almuerzo y, cada hora, anota lo que pulió cada una (W y tallas).
create table if not exists public.persona_dia (
  fecha date not null,
  persona_id bigint not null references public.personas(id),
  centro text not null,
  almuerzo time,                 -- sale a almorzar a esta hora (dura los minutos de almuerzo de la planta)
  sale time,                     -- se va a esta hora y no vuelve (por ejemplo, sin almuerzo)
  no_vino boolean not null default false,
  por uuid default auth.uid(),
  en timestamptz not null default now(),
  primary key (fecha, persona_id)
);
create table if not exists public.unidades_persona (
  id bigserial primary key,
  fecha date not null,
  persona_id bigint not null references public.personas(id),
  centro text not null,
  task_id text not null,
  talla text,
  unidades integer not null check (unidades > 0),
  hora timestamptz not null default now(),
  por uuid default auth.uid(),
  anulado boolean not null default false
);
create index if not exists unidades_persona_fecha on public.unidades_persona (fecha, centro);
alter table public.persona_dia enable row level security;
alter table public.unidades_persona enable row level security;
create policy persona_dia_ver on public.persona_dia for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy persona_dia_crear on public.persona_dia for insert to authenticated with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy persona_dia_cambiar on public.persona_dia for update to authenticated using (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy unidades_persona_ver on public.unidades_persona for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy unidades_persona_crear on public.unidades_persona for insert to authenticated with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy unidades_persona_cambiar on public.unidades_persona for update to authenticated using (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
grant select, insert, update on public.persona_dia, public.unidades_persona to authenticated;
grant usage on sequence public.unidades_persona_id_seq to authenticated;
