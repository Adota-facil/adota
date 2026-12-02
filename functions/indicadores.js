const normalizar = (v) => String(v ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
const categoria = (e) => ['cachorro','cao','caes'].includes(normalizar(e)) ? 'caes' : ['gato','gatos'].includes(normalizar(e)) ? 'gatos' : 'outros';
const data = (v) => typeof v?.toDate === 'function' ? v.toDate() : v instanceof Date ? v : typeof v === 'string' ? new Date(v) : null;
const mes = (v) => {
  const d = data(v);
  return d && Number.isFinite(d.getTime()) ? d.toISOString().slice(0, 7) : null;
};
function calcular(animais, usuarios, solicitacoes, filtro = {}, agora = new Date()) {
  const { especie, localizacao, inicio, fim } = filtro;
  const noPeriodo = (v) => {
    const d = data(v);
    if (!inicio && !fim) return true;
    if (!d || !Number.isFinite(d.getTime())) return false;
    const dia = d.toISOString().slice(0, 10);
    return (!inicio || dia >= inicio) && (!fim || dia <= fim);
  };
  const base = animais.filter(a => (!especie || categoria(a.especie) === categoria(especie)) &&
    (!localizacao || normalizar(a.localizacao).includes(normalizar(localizacao))));
  const pets = base.filter(a => noPeriodo(a.criadoEm));
  const adotados = pets.filter(a => a.adotado === true);
  const especies = { caes: 0, gatos: 0, outros: 0 };
  const arquivados = pets.filter(a => a.arquivadoEm && a.adotado !== true).length;
  const localidades = Object.create(null);
  const mensal = Object.create(null);
  const registro = m => mensal[m] ??= { cadastrados: 0, adotados: 0 };
  for (const a of pets) {
    especies[categoria(a.especie)]++;
    const local = String(a.localizacao || 'Não informado');
    localidades[local] = (localidades[local] || 0) + 1;
    const m = mes(a.criadoEm);
    if (m) registro(m).cadastrados++;
  }
  for (const a of base) {
    const m = mes(a.adotadoEm);
    if (a.adotado === true && m && noPeriodo(a.adotadoEm)) registro(m).adotados++;
  }
  const tempos = adotados.map(a => {
    const c = data(a.criadoEm), d = data(a.adotadoEm);
    return c && d ? (d - c) / 86400000 : NaN;
  }).filter(n => Number.isFinite(n) && n >= 0);
  return {
    totalAnimais: pets.length, adotados: adotados.length, disponiveis: pets.length - adotados.length - arquivados, arquivados,
    taxaAdocao: pets.length ? Math.round(adotados.length / pets.length * 1000) / 10 : 0,
    ...especies, usuarios: usuarios.length,
    anunciantes: usuarios.filter(u => ['anunciante','ambos'].includes(u.tipo)).length,
    ongs: usuarios.filter(u => normalizar(u.tipoAnunciante) === 'ong').length,
    machos: pets.filter(a => normalizar(a.genero) === 'macho').length,
    femeas: pets.filter(a => normalizar(a.genero) === 'femea').length,
    solicitacoes: solicitacoes.length,
    solicitacoesPendentes: solicitacoes.filter(s => normalizar(s.status) === 'pendente').length,
    vacinados: pets.filter(a => normalizar(a.statusSaude).split(',').map(s=>s.trim()).includes('vacinado')).length,
    castrados: pets.filter(a => normalizar(a.statusSaude).split(',').map(s=>s.trim()).includes('castrado')).length,
    aguardando90Dias: pets.filter(a => !a.adotado && !a.arquivadoEm && data(a.criadoEm) && (agora - data(a.criadoEm)) >= 90 * 86400000).length,
    adocoesSemData: adotados.filter(a => !mes(a.adotadoEm)).length,
    tempoMedioDias: tempos.length ? Math.round(tempos.reduce((a,b)=>a+b,0)/tempos.length) : null,
    localidades, mensal: Object.keys(mensal).sort().map(m => ({mes:m,...mensal[m]})),
  };
}
module.exports = { calcular };
