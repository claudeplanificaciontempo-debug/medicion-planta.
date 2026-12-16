// Lógica sin pantalla: lectura de archivos y cálculos. Se usa en la página y en las pruebas.
(function (raiz) {
  const ALIAS = {
    task_id: ['id', 'ID', 'Id'],
    w: ['x_studio_many2one_field_RLFKj', 'Orden de fabricación', 'Orden de produccion', 'W'],
    cliente: ['partner_id', 'Cliente'],
    fecha_entrega: ['x_studio_fecha_entrega', 'Fecha de entrega', 'Fecha entrega'],
    mes: ['project_id', 'Proyecto'],
    oc: ['x_studio_ocd_1', 'OC', 'ODC'],
    estilo: ['x_studio_stilo', 'Estilo', 'Stilo', 'REF'],
    nombre: ['name', 'Título', 'Nombre'],
    categoria_padre: ['mrp_product_category_parent_id', 'Categoría padre'],
    categoria: ['mrp_product_category_id', 'Categoría'],
    color: ['x_studio_color', 'Color'],
    estado: ['x_studio_estado', 'Estado'],
    etapa: ['stage_id', 'Etapa'],
    puntadas: ['x_studio_numero_puntadas', 'Número de puntadas', 'Numero de puntadas'],
    departamento: ['x_studio_departamento_1', 'Departamento'],
    tecnica: ['x_studio_selection_field_qW0iK', 'Tecnica', 'Técnica', 'Técnicas'],
    cantidad: ['x_studio_pedido', 'Pedido'],
    produccion_total: ['x_studio_produccin_total', 'Producción total', 'Produccion total'],
    pvp: ['x_studio_pvp', 'PVP'],
    total: ['x_studio_total', 'Total'],
    foto: ['x_avatar_image', 'Avatar', 'image_1920', 'Imagen']
  };
  const ALIAS_OT = {
    w: ['Orden de fabricación', 'production_id'],
    centro: ['Centro de producción', 'workcenter_id'],
    duracion_real: ['Duración real', 'duration'],
    estado_duracion: ['Estado Duración'],
    fecha_inicio: ['Fecha de inicio', 'date_start'],
    fecha_fin: ['Fecha final', 'date_finished'],
    empleados: ['Nro. Empleados'],
    puntadas: ['Num. Puntadas'],
    operacion: ['Operaciones', 'operation_id'],
    cantidad: ['Pedido'],
    produccion_total: ['Producción Total']
  };
  const NUMEROS = ['puntadas', 'cantidad', 'produccion_total', 'pvp', 'total', 'duracion_real', 'empleados'];

  function limpio(s) { return s == null ? '' : String(s).trim(); }
  function num(s) {
    s = limpio(s);
    if (!s) return null;
    if (s.includes(',') && s.includes('.')) {
      s = s.lastIndexOf(',') > s.lastIndexOf('.') ? s.replace(/\./g, '').replace(',', '.') : s.replace(/,/g, '');
    } else if (s.includes(',')) s = s.replace(',', '.');
    s = s.replace(/[^0-9.\-]/g, '');
    const n = parseFloat(s);
    return isNaN(n) ? null : n;
  }
  function fecha(s) {
    s = limpio(s);
    let m = s.match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (m) return `${m[1]}-${m[2]}-${m[3]}`;
    m = s.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})/);
    if (m) return `${m[3]}-${m[2].padStart(2, '0')}-${m[1].padStart(2, '0')}`;
    return null;
  }
  function fechaHora(s) {
    s = limpio(s);
    const m = s.match(/^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2}(:\d{2})?)/);
    return m ? `${m[1]}T${m[2].length === 5 ? m[2] + ':00' : m[2]}-05:00` : null;
  }
  function buscarColumnas(cabecera, alias) {
    const mapa = {};
    const norm = (x) => limpio(x).toLowerCase();
    const cab = cabecera.map(norm);
    for (const [campo, nombres] of Object.entries(alias)) {
      for (const n of nombres) {
        const i = cab.indexOf(norm(n));
        if (i >= 0) { mapa[campo] = cabecera[i]; break; }
      }
    }
    return mapa;
  }
  function leerTareas(filas, cabecera) {
    const mapa = buscarColumnas(cabecera, ALIAS);
    if (!mapa.task_id) throw new Error('El archivo no tiene la columna ID de la tarea.');
    const pedidos = [], fotos = {}, avisos = [];
    const vistos = new Set();
    for (const f of filas) {
      const id = limpio(f[mapa.task_id]);
      if (!id) continue;
      if (vistos.has(id)) { avisos.push(`ID repetido: ${id}`); continue; }
      vistos.add(id);
      const p = { task_id: id };
      for (const campo of Object.keys(mapa)) {
        if (campo === 'task_id' || campo === 'foto') continue;
        const v = f[mapa[campo]];
        if (campo === 'fecha_entrega') p[campo] = fecha(v);
        else if (NUMEROS.includes(campo)) p[campo] = num(v);
        else p[campo] = limpio(v) || null;
      }
      if (mapa.foto && limpio(f[mapa.foto])) fotos[id] = limpio(f[mapa.foto]);
      pedidos.push(p);
    }
    return { pedidos, fotos, columnas: Object.keys(mapa), avisos };
  }
  function leerOTs(filas, cabecera) {
    const mapa = buscarColumnas(cabecera, ALIAS_OT);
    if (!mapa.w || !mapa.centro) throw new Error('El archivo no tiene las columnas Orden de fabricación y Centro de producción.');
    const ots = [];
    for (const f of filas) {
      const w = limpio(f[mapa.w]);
      const centro = limpio(f[mapa.centro]).toUpperCase();
      if (!w || !centro) continue;
      const o = { w, centro };
      for (const campo of Object.keys(mapa)) {
        if (campo === 'w' || campo === 'centro') continue;
        const v = f[mapa[campo]];
        if (campo.startsWith('fecha_')) o[campo] = fechaHora(v);
        else if (NUMEROS.includes(campo) || campo === 'puntadas') o[campo] = num(v);
        else o[campo] = limpio(v) || null;
      }
      ots.push(o);
    }
    return ots;
  }
  function leerSAM(filas, cabecera) {
    const mapa = buscarColumnas(cabecera, { estilo: ['estilo', 'REF', 'referencia', 'x_studio_stilo'], centro: ['centro', 'grupo', 'proceso'], sam: ['sam', 'minutos', 'tiempo estandar', 'tiempo estándar'] });
    if (!mapa.estilo || !mapa.centro || !mapa.sam) throw new Error('El archivo de SAM necesita las columnas estilo, centro y sam.');
    const out = [];
    for (const f of filas) {
      const estilo = limpio(f[mapa.estilo]), centro = limpio(f[mapa.centro]).toUpperCase(), sam = num(f[mapa.sam]);
      if (estilo && centro && sam > 0) out.push({ estilo, centro, sam });
    }
    return out;
  }
  function leerPlan(filas, cabecera) {
    const mapa = buscarColumnas(cabecera, { fecha: ['fecha', 'dia', 'día'], centro: ['centro', 'modulo', 'módulo'], w: ['w', 'orden de fabricación', 'orden'], estilo: ['estilo', 'ref', 'referencia'], unidades: ['unidades', 'cantidad', 'meta', 'plan'] });
    if (!mapa.fecha || !mapa.centro || !mapa.unidades) throw new Error('El plan necesita las columnas fecha, centro (o módulo) y unidades.');
    const out = [];
    for (const f of filas) {
      const d = fecha(f[mapa.fecha]), centro = limpio(f[mapa.centro]).toUpperCase(), u = num(f[mapa.unidades]);
      if (!d || !centro || u == null) continue;
      out.push({ fecha: d, centro, w: mapa.w ? limpio(f[mapa.w]) || null : null, estilo: mapa.estilo ? limpio(f[mapa.estilo]) || null : null, unidades: Math.round(u) });
    }
    return out;
  }
  function minutosEntre(hi, hf) {
    const a = hi.split(':').map(Number), b = hf.split(':').map(Number);
    return (b[0] * 60 + b[1]) - (a[0] * 60 + a[1]);
  }
  // Agrupa registros (de v_registros) y plan por la clave que se pida
  function resumir(registros, plan, clave) {
    const g = {};
    const k = (x) => clave(x);
    for (const r of registros) {
      const id = k(r);
      const a = g[id] || (g[id] = { clave: id, unidades: 0, producidos: 0, disponibles: 0, perdidos: 0, sinSam: 0, plan: 0, registros: 0 });
      a.unidades += r.unidades || 0;
      a.disponibles += Number(r.minutos_disponibles) || 0;
      a.perdidos += r.minutos_perdidos || 0;
      a.registros += 1;
      if (r.sam == null) a.sinSam += r.unidades || 0; else a.producidos += Number(r.minutos_producidos) || 0;
    }
    for (const p of plan || []) {
      const id = k(p);
      const a = g[id] || (g[id] = { clave: id, unidades: 0, producidos: 0, disponibles: 0, perdidos: 0, sinSam: 0, plan: 0, registros: 0 });
      a.plan += p.unidades || 0;
    }
    for (const a of Object.values(g)) {
      a.eficiencia = a.disponibles > 0 ? a.producidos / a.disponibles : null;
      a.eficacia = a.plan > 0 ? a.unidades / a.plan : null;
    }
    return Object.values(g);
  }
  const api = { ALIAS, ALIAS_OT, num, fecha, fechaHora, buscarColumnas, leerTareas, leerOTs, leerSAM, leerPlan, minutosEntre, resumir };
  if (typeof module !== 'undefined') module.exports = api; else raiz.Logica = api;
})(this);
