-- Una W no puede tener dos tiempos abiertos en el mismo módulo, y un tiempo no puede tener dos pausas abiertas.
create unique index if not exists registros_un_abierto_ux on public.registros (task_id, centro) where hora_fin is null and not anulado;
create unique index if not exists pausas_una_abierta_ux on public.pausas (registro_id) where fin is null;
