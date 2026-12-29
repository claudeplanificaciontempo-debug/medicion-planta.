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
    produccion_total: ['Producción Total'],
    estado: ['Estado', 'state'],
    fase: ['Fase', 'Etapa']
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
  // ---------- Órdenes de trabajo cerradas en Odoo -> registro por validar ----------
  const aLocal = (iso) => iso ? new Date(Date.parse(iso) - 5 * 3600e3).toISOString().slice(0, 19) : null;
  const hhmmss = (min) => { const h = Math.floor(min / 60), m = Math.round(min % 60); return String(h).padStart(2, '0') + ':' + String(m).padStart(2, '0') + ':00'; };
  const claveOT = (o) => `${o.w}|${o.centro}|${Date.parse(o.fecha_fin)}`;
  const otCerrada = (o) => !!o.fecha_fin && (!o.estado || /terminad|done|hecho|cerrad/i.test(o.estado));
  function estadoOT(o) {
    if (otCerrada(o)) return 'ok';
    if (/progreso|progress/i.test(o.estado || '') || (!o.estado && o.fecha_inicio)) return 'proc';
    return 'pend';
  }
  // n = cuántas OT tiene la W en ese centro (las unidades de la W se reparten entre ellas)
  function otARegistro(o, n, task_id) {
    const fin = aLocal(o.fecha_fin), ini = aLocal(o.fecha_inicio);
    const dur = Math.max(1, Number(o.duracion_real) || 0);
    const emp = Number(o.empleados) > 0 ? Number(o.empleados) : 1;
    const fecha = fin.slice(0, 10);
    const pasado = ini ? (Date.parse(o.fecha_fin) - Date.parse(o.fecha_inicio)) / 60000 : 0;
    const r = { task_id, centro: o.centro, fecha, unidades: Math.round((Number(o.produccion_total) || 0) / (n || 1)), minutos_perdidos: 0, termino: false, ot_clave: claveOT(o) };
    let varios = false;
    if (ini && ini.slice(0, 10) === fecha && pasado >= dur && ini.slice(11) < fin.slice(11)) {
      Object.assign(r, { hora_inicio: ini.slice(11), hora_fin: fin.slice(11), minutos_pausa: Math.floor(pasado - dur), personas: emp });
    } else {
      varios = true;
      const m = Math.min(Math.round(dur), 1439) || 1; const desde = m <= 1019 ? 420 : 0;
      Object.assign(r, { hora_inicio: hhmmss(desde), hora_fin: hhmmss(desde + m), minutos_pausa: 0, personas: Math.round(emp * dur / m * 100) / 100 });
    }
    r.notas = 'De órdenes de trabajo de Odoo' + (varios ? '. OT de varios días: los minutos van en el día de cierre' : '');
    return r;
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
  // "M3", "Módulo 3", "modulo 3" -> "MODULO 3"; el resto en mayúsculas
  function normCentro(v) {
    const t = limpio(v).toUpperCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
    const m = t.match(/^(?:M|MOD|MODULO)\.?\s*(\d+)$/);
    return m ? 'MODULO ' + Number(m[1]) : t;
  }
  // Metas diarias de Ingeniería: fecha, centro o módulo, meta en unidades, eficiencia meta (opcional)
  function leerMetas(filas, cabecera) {
    const mapa = buscarColumnas(cabecera, { fecha: ['fecha', 'dia', 'día'], centro: ['centro', 'modulo', 'módulo', 'mod', 'mód.'], unidades: ['meta', 'unidades', 'meta unidades', 'cantidad'], eficiencia: ['eficiencia', 'eficiencia meta', 'efic. meta', 'efic meta', '% eficiencia'], periodo: ['periodo', 'período', 'tipo', 'tipo de meta'] });
    if (!mapa.fecha || !mapa.centro || !mapa.unidades) throw new Error('El archivo de metas necesita las columnas fecha, módulo (o centro) y meta.');
    const vistos = new Map();
    for (const f of filas) {
      const bruto = limpio(f[mapa.unidades]);
      const d = fecha(f[mapa.fecha]), centro = normCentro(f[mapa.centro]), u = num(/^\d{1,3}(\.\d{3})+$/.test(bruto) ? bruto.replace(/\./g, '') : bruto);
      if (!d || !centro || u == null) continue;
      let e = mapa.eficiencia ? num(String(f[mapa.eficiencia] || '').replace('%', '')) : null;
      if (e != null && e <= 2) e = e * 100;
      const per = mapa.periodo ? periodoDe(f[mapa.periodo]) : 'dia';
      const ini = inicioPeriodo(d, per);
      vistos.set(ini + '|' + centro + '|' + per, { fecha: ini, centro, periodo: per, unidades: Math.round(u), eficiencia: e > 0 ? Math.round(e * 10) / 10 : null });
    }
    return [...vistos.values()];
  }
  // Revisa un registro antes de guardarlo. Devuelve { bloqueos: [], avisos: [] } en palabras simples.
  // r: el registro nuevo con minutos_trabajados, sam; otros: registros del mismo centro y día; pedido: {cantidad}; yaHechas: unidades ya registradas del pedido en ese centro
  function revisarRegistro(r, otros, pedido, yaHechas) {
    const bloqueos = [], avisos = [];
    const min = r.minutos_trabajados, disp = r.personas * min;
    if (!(min > 0)) bloqueos.push('La hora de fin tiene que ser después del inicio, contando las pausas.');
    if (min > 720) avisos.push(`El registro dura ${Math.round(min / 6) / 10} horas; revisa las horas.`);
    if (r.personas > 25) avisos.push(`${r.personas} personas es mucho para un módulo; revisa el número.`);
    if (disp > 0 && (r.minutos_perdidos || 0) + (r.minutos_ausentismo || 0) > disp) bloqueos.push('Los minutos improductivos más el ausentismo son más que los minutos disponibles.');
    for (const o of otros || []) {
      if (o.task_id === r.task_id && o.hora_inicio.slice(0, 5) === r.hora_inicio && o.hora_fin.slice(0, 5) === r.hora_fin && o.unidades === r.unidades) {
        bloqueos.push('Este registro ya está guardado: mismo pedido, mismas horas y mismas unidades.'); break;
      }
    }
    const cruces = (otros || []).filter(o => o.hora_inicio.slice(0, 5) < r.hora_fin && r.hora_inicio < o.hora_fin.slice(0, 5));
    if (cruces.length) avisos.push(`Las horas se cruzan con ${cruces.length === 1 ? 'otro registro' : cruces.length + ' registros'} de este centro (${cruces.map(o => o.hora_inicio.slice(0, 5) + ' a ' + o.hora_fin.slice(0, 5)).join(', ')}).`);
    const personasDia = [...new Set((otros || []).map(o => Number(o.personas)))];
    if (personasDia.length && !personasDia.includes(Number(r.personas))) avisos.push(`Hoy este centro tiene otros registros con ${personasDia.join(' y ')} personas, y este con ${r.personas}.`);
    if (r.sam && disp > 0) {
      const e = r.unidades * r.sam / disp;
      if (e > 1.2) avisos.push(`La eficiencia sale ${Math.round(e * 1000) / 10} %, más de 120 %. Revisa unidades, personas, horas o el SAM.`);
      else if (e < 0.2 && r.unidades > 0) avisos.push(`La eficiencia sale ${Math.round(e * 1000) / 10} %, menos de 20 %. Revisa unidades, personas u horas.`);
    }
    if (!r.sam) avisos.push('Este estilo no tiene SAM para este centro; la eficiencia no se podrá calcular hasta que lo pongas.');
    if (pedido && pedido.cantidad > 0 && (yaHechas || 0) + r.unidades > pedido.cantidad * 1.05) avisos.push(`Con este registro van ${(yaHechas || 0) + r.unidades} unidades en este centro y el pedido es de ${pedido.cantidad}.`);
    return { bloqueos, avisos };
  }
  // Ritmo esperado a una hora del día, con jornada 7:50 a 16:20 y comida de 12:00 a 12:30
  function avanceJornada(hhmm, inicio = '07:50', fin = '16:20', comida = ['12:00', '12:30']) {
    const m = (h) => { const [a, b] = h.split(':').map(Number); return a * 60 + b; };
    const t = m(hhmm), i = m(inicio), f = m(fin), c0 = m(comida[0]), c1 = m(comida[1]);
    const total = f - i - (c1 - c0);
    const tt = Math.min(Math.max(t, i), f);
    const hecho = tt - i - Math.max(0, Math.min(tt, c1) - c0);
    return Math.max(0, Math.min(1, hecho / total));
  }
  // fechaFija: para el plan semanal, que no trae fecha (se guarda en el lunes de la semana)
  function leerPlan(filas, cabecera, fechaFija) {
    const mapa = buscarColumnas(cabecera, { fecha: ['fecha', 'dia', 'día'], centro: ['centro', 'modulo', 'módulo', 'modulos', 'módulos'], w: ['w', 'orden de fabricación', 'orden de fabricacion', 'orden de producción', 'orden de produccion', 'orden'], estilo: ['estilo', 'ref', 'referencia'], unidades: ['unidades', 'cantidad', 'meta', 'plan'] });
    if ((!mapa.fecha && !fechaFija) || !mapa.centro || (!mapa.unidades && !mapa.w)) throw new Error(fechaFija ? 'El plan necesita las columnas módulo y W (orden de producción).' : 'El plan necesita las columnas fecha, centro (o módulo) y W.');
    const out = [];
    for (const f of filas) {
      const d = fechaFija || fecha(f[mapa.fecha]), centro = normCentro(f[mapa.centro]), u = mapa.unidades ? num(f[mapa.unidades]) : null;
      const w = mapa.w ? limpio(f[mapa.w]) || null : null;
      if (!d || !centro || (u == null && !w)) continue;
      out.push({ fecha: d, centro, w, estilo: mapa.estilo ? limpio(f[mapa.estilo]) || null : null, unidades: u == null ? null : Math.round(u) });
    }
    return out;
  }
  function minutosEntre(hi, hf) {
    const a = hi.split(':').map(Number), b = hf.split(':').map(Number);
    return (b[0] * 60 + b[1]) - (a[0] * 60 + a[1]);
  }
  // Agrupa registros (de v_registros) y plan por la clave que se pida
  // Períodos: día, semana (de lunes a domingo) y mes. Las fechas van como AAAA-MM-DD.
  function periodoDe(v) { const t = String(v || '').toLowerCase(); return /sem/.test(t) ? 'semana' : /mes|mens/.test(t) ? 'mes' : 'dia'; }
  function inicioPeriodo(f, periodo) {
    if (!f) return f;
    if (periodo === 'mes') return f.slice(0, 7) + '-01';
    if (periodo === 'semana') { const d = new Date(f + 'T12:00:00Z'); d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7); return d.toISOString().slice(0, 10); }
    return f;
  }
  function finPeriodo(f, periodo) {
    const d = new Date(inicioPeriodo(f, periodo) + 'T12:00:00Z');
    if (periodo === 'mes') { d.setUTCMonth(d.getUTCMonth() + 1); d.setUTCDate(0); }
    if (periodo === 'semana') d.setUTCDate(d.getUTCDate() + 6);
    return d.toISOString().slice(0, 10);
  }
  const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  const DIAS = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
  function nombrePeriodo(f, periodo) {
    if (!f) return 'Sin fecha';
    const dm = (x) => +x.slice(8, 10) + '-' + MESES[+x.slice(5, 7) - 1];
    if (periodo === 'mes') { const m = MESES[+f.slice(5, 7) - 1]; return m.charAt(0).toUpperCase() + m.slice(1) + ' ' + f.slice(0, 4); }
    if (periodo === 'semana') return 'Semana del ' + dm(inicioPeriodo(f, 'semana')) + ' al ' + dm(finPeriodo(f, 'semana'));
    return DIAS[new Date(f + 'T12:00:00Z').getUTCDay()] + ' ' + dm(f);
  }
  function resumir(registros, plan, clave) {
    const g = {};
    const k = (x) => clave(x);
    for (const r of registros) {
      const id = k(r);
      const a = g[id] || (g[id] = { clave: id, unidades: 0, producidos: 0, disponibles: 0, perdidos: 0, ausentismo: 0, sinSam: 0, plan: 0, registros: 0, enPlan: 0 });
      a.ausentismo += r.minutos_ausentismo || 0;
      a.unidades += r.unidades || 0;
      // eficacia: solo cuentan las unidades de W que estaban en el plan (si el registro no dice, cuenta)
      if (r._enPlan !== false) a.enPlan += r.unidades || 0;
      a.perdidos += r.minutos_perdidos || 0;
      a.registros += 1;
      // Regla de Planificación (29-dic): el tiempo de W sin SAM cuenta como disponible y no producido (baja la eficiencia
      // y se avisa); sus unidades se cuentan aparte en sinSam. «No aplica»: no cuenta en nada.
      if (!r.no_aplica) {
        a.disponibles += Number(r.minutos_disponibles) || 0;
        if (r.sam == null) { a.sinSam += r.unidades || 0; a.minSinSam = (a.minSinSam || 0) + (Number(r.minutos_disponibles) || 0); a.conSinSam = true; }
        else { a.producidos += Number(r.minutos_producidos) || 0; a.conSam = true; }
      }
    }
    for (const p of plan || []) {
      const id = k(p);
      const a = g[id] || (g[id] = { clave: id, unidades: 0, producidos: 0, disponibles: 0, perdidos: 0, ausentismo: 0, sinSam: 0, plan: 0, registros: 0, enPlan: 0 });
      a.plan += p.unidades || 0;
    }
    for (const a of Object.values(g)) {
      a.eficiencia = a.disponibles > 0 && (a.conSam || !a.conSinSam) ? a.producidos / a.disponibles : null;
      a.eficacia = a.plan > 0 ? a.enPlan / a.plan : null;
    }
    return Object.values(g);
  }

  // ---------- Tallas del pedido (Lista Pedido / Líneas de LdM) ----------
  const TALLA_NORM = { XXSMALL: 'XXS', XSMALL: 'XS', SMALL: 'S', MEDIUM: 'M', LARGE: 'L', XLARGE: 'XL', XXLARGE: 'XXL', XXXLARGE: 'XXXL', '2XL': 'XXL', '3XL': 'XXXL', UNICA: 'Única', 'ÚNICA': 'Única' };
  const AJUSTES = { REGULAR: '', SLIM: 'Slim', RELAXED: 'Relaxed', TALL: 'Tall', PETITE: 'Petite', OVERSIZE: 'Oversize' };
  function tallaDeLinea(texto) {
    let t = limpio(texto).toUpperCase();
    if (!t) return null;
    // "SUDADERA- S- CELESTE -": la talla va entre guiones antes del color
    let m = t.match(/-\s*([A-Z0-9/]{1,6})\s*-\s*[^-]*-?\s*$/);
    if (m) return TALLA_NORM[m[1]] || m[1];
    const pal = t.split(/\s+/); let ajuste = '';
    if (pal.length > 1 && pal[pal.length - 1] in AJUSTES) ajuste = AJUSTES[pal.pop()];
    t = pal.join(' ');
    m = t.match(/(\d{2}X\d{2}|XXXLARGE|XXLARGE|XLARGE|XXSMALL|XSMALL|SMALL|MEDIUM|LARGE|ÚNICA|UNICA)$/) || t.match(/(?:^|[\s\-])(XXXL|XXL|XXS|3XL|2XL|XL|XS|S|M|L|\d{1,2}R|\d{1,2})$/);
    if (!m) {
      // talla en medio: "NAVY XSMALL CROP TOP", "CHOCOLATE SMALL WIDE LEG"
      const largas = pal.filter(p => /^(XXXLARGE|XXLARGE|XLARGE|XXSMALL|XSMALL|SMALL|MEDIUM|LARGE)$/.test(p));
      if (largas.length !== 1) return null;
      m = [null, largas[0]];
    }
    let x = TALLA_NORM[m[1]] || m[1].replace(/^(\d{2})X(\d{2})$/, '$1x$2');
    return ajuste ? x + ' ' + ajuste : x;
  }
  function leerTallas(filas, cabecera) {
    const cab = cabecera || Object.keys(filas[0] || {});
    const n = (x) => limpio(x).toLowerCase();
    const colW = cab.find(c => /orden de producci/.test(n(c))) || cab.find(c => /^(w|orden)$/.test(n(c)));
    const colLinea = cab.find(c => /l[ií]neas de ldm$/.test(n(c))) || cab.find(c => /l[ií]neas/.test(n(c)) && !/ean|cantidad|producto\//.test(n(c)));
    const colCant = cab.find(c => /cantidad|qty/.test(n(c)));
    if (!colW || !colLinea) throw new Error('el archivo no trae las columnas Orden de producción y Lista Pedido/Líneas de LdM.');
    const porW = new Map(); let w = null; const sinTalla = [];
    for (const f of filas) {
      const ww = limpio(f[colW]); if (ww) w = ww;
      const linea = limpio(f[colLinea]); if (!w || !linea) continue;
      const talla = tallaDeLinea(linea);
      if (!talla) { sinTalla.push(w + ': ' + linea); continue; }
      const l = porW.get(w) || []; porW.set(w, l);
      const c0 = colCant ? num(f[colCant]) : null, cant = c0 == null || isNaN(c0) ? null : Math.round(c0);
      const ya = l.find(x => x.talla === talla);
      if (ya) { if (cant != null) ya.pedido = (ya.pedido || 0) + cant; continue; }
      l.push({ w, talla, orden: l.length, pedido: cant });
    }
    return { porW, conCantidad: !!colCant, sinTalla };
  }
  const api = { claveOT, otCerrada, estadoOT, otARegistro, aLocal, ALIAS, ALIAS_OT, num, fecha, fechaHora, buscarColumnas, leerTareas, leerOTs, leerSAM, leerPlan, leerMetas, leerTallas, tallaDeLinea, normCentro, revisarRegistro, avanceJornada, minutosEntre, resumir, periodoDe, inicioPeriodo, finPeriodo, nombrePeriodo };
  if (typeof module !== 'undefined') module.exports = api; else raiz.Logica = api;
})(this);
