export const pages = Object.freeze({
  resumo: 'Visão geral', animais: 'Animais', adotados: 'Animais adotados',
  usuarios: 'Usuários', denuncias: 'Denúncias', auditoria: 'Auditoria',
});
export const adminGroup = page => page === 'adotados' ? 'animais' : page;
export function recordsFor(page, items, search = '') {
  const q = search.trim().toLocaleLowerCase('pt-BR');
  return items.filter(item => (page !== 'adotados' || item.adotado === true)
    && (!q || Object.values(item).filter(v => typeof v === 'string' || typeof v === 'number')
      .some(v => String(v).toLocaleLowerCase('pt-BR').includes(q))));
}
export function filtersFrom(values) {
  const query = new URLSearchParams();
  for (const name of ['inicio', 'fim', 'especie', 'localizacao']) {
    const value = String(values.get(name) || '').trim();
    if (value) query.set(name, value);
  }
  if (query.get('inicio') && query.get('fim') && query.get('inicio') > query.get('fim'))
    throw new Error('A data inicial não pode ser posterior à final.');
  return query;
}
export function actionFor(page, row, uid) {
  if (typeof row.id !== 'string' || !row.id || row.id.includes('/') || ['.', '..'].includes(row.id)) return null;
  const id = encodeURIComponent(row.id);
  if (page === 'usuarios' && row.id !== uid && row.administrador === false && row.contaInexistente === false)
    return {path: '/admin/usuarios/' + id + '/' + (row.bloqueado ? 'desbloquear' : 'bloquear'), label: row.bloqueado ? 'Desbloquear' : 'Bloquear'};
  if (page === 'animais' && row.adotado !== true) return {path: '/admin/animais/' + id + '/arquivar', label: 'Arquivar'};
  if (page === 'denuncias' && row.status === 'pendente') return {path: '/admin/denuncias/' + id + '/resolver', label: 'Resolver'};
  return null;
}
export class ApiError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}
export async function requestApi(base, token, path, {method = 'GET', query, body, signal, fetcher = fetch} = {}) {
  if (!token) throw new ApiError(401, 'Sessão não autenticada.');
  const root = new URL(base);
  if (root.protocol !== 'https:' || root.username || root.password || !path.startsWith('/') || path.startsWith('//'))
    throw new Error('Endereço da API inválido.');
  const url = new URL(path, root);
  if (url.origin !== root.origin) throw new Error('Destino não autorizado.');
  if (query) url.search = query.toString();
  const response = await fetcher(url, {
    method, headers: {Authorization: 'Bearer ' + token, ...(body ? {'Content-Type': 'application/json'} : {})},
    ...(body ? {body: JSON.stringify(body)} : {}), cache: 'no-store', credentials: 'omit',
    redirect: 'error', signal,
  });
  let data;
  try { data = await response.json(); } catch { throw new ApiError(response.status, 'Resposta inválida da API.'); }
  if (!response.ok) throw new ApiError(response.status, typeof data?.erro === 'string' ? data.erro : 'Não foi possível concluir a operação.');
  return data;
}
