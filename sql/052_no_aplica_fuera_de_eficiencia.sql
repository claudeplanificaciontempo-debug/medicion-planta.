-- Estado: escrito el 29-dic; se aplica en Supabase cuando Planificación lo apruebe.
-- SAM "No aplica" (0): esos tiempos no entran en la eficiencia ni cuentan como unidades sin SAM (pedido de Planificación, 29-dic).
create or replace view public.v_registros as
 SELECT r.id, r.task_id, r.centro, r.fecha, r.hora_inicio, r.hora_fin, r.minutos_pausa, r.personas, r.unidades,
    r.minutos_perdidos, r.motivo_perdida, r.minutos_ausentismo, r.notas, r.sam_usado, r.anulado, r.motivo_anulacion,
    r.anulado_por, r.por, r.creado, p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria, p.categoria_padre,
    c.grupo_sam, c.es_modulo,
    NULLIF(COALESCE(r.sam_usado, s.sam), 0) AS sam,
    GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_trabajados,
    COALESCE(r.personas_ef, r.personas) * GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_disponibles,
    r.unidades::numeric * NULLIF(COALESCE(r.sam_usado, s.sam), 0) AS minutos_producidos,
    r.termino, p.foto_path, r.personas_ef,
    (COALESCE(r.sam_usado, s.sam) = 0) AS no_aplica
   FROM registros r
     JOIN pedidos p ON p.task_id = r.task_id
     LEFT JOIN centros c ON c.nombre = r.centro
     LEFT JOIN sam s ON s.estilo = p.estilo AND s.centro = COALESCE(c.grupo_sam, r.centro)
  WHERE NOT r.anulado AND r.hora_fin IS NOT NULL;
