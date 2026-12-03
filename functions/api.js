const { calcular } = require('./indicadores');
const { contarTransicoes } = require('./historico');

function criarApi({getAuth,getFirestore,administrar}) {
  return async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const path = req.path.replace(/^\/api(?=\/)/, '').replace(/\/$/, '');
  if (path === '/health' && req.method === 'GET') return res.json({status:'ok'});
  const token = /^Bearer (\S+)$/.exec(req.get('Authorization') || '');
  if (!token) return res.status(401).json({erro:'Autenticação necessária'});
  let usuario;
  try { usuario = await getAuth().verifyIdToken(token[1], true); }
  catch { return res.status(401).json({erro:'Token inválido'}); }
  const contato = /^\/animais\/([^/]{1,150})\/contato$/.exec(path);
  const consultaContato = contato && req.method === 'GET';
  if (!consultaContato && usuario.admin !== true) {
    return res.status(403).json({erro:'Acesso administrativo necessário'});
  }
  try {
    const perfil = await getFirestore().collection('usuarios').doc(usuario.uid).get();
    if (perfil.data()?.bloqueado === true) {
      return res.status(403).json({erro:'Conta bloqueada'});
    }
  } catch (erro) {
    console.error('Falha ao verificar bloqueio', erro.code || 'unknown');
    return res.status(503).json({erro:'Não foi possível verificar o acesso'});
  }
  if (consultaContato) {
    try {
      if (['.','..'].includes(contato[1])) return res.status(400).json({erro:'Identificador inválido'});
      const db = getFirestore();
      const pet = await db.collection('animais').doc(contato[1]).get();
      const dono = pet.data()?.anuncianteId;
      if (!pet.exists || pet.data()?.adotado === true || !dono) return res.status(404).json({erro:'Animal indisponível'});
      const perfil = (await db.collection('usuarios').doc(dono).get()).data();
      if (!perfil || perfil.bloqueado === true || !['anunciante','ambos'].includes(perfil.tipo)) return res.status(404).json({erro:'Contato indisponível'});
      let telefone = String(perfil.telefone || '').replace(/\D/g,'');
      if (telefone.length === 10 || telefone.length === 11) telefone = '55' + telefone;
      if (!/^55[1-9]\d{9,10}$/.test(telefone)) return res.status(404).json({erro:'Contato indisponível'});
      return res.json({telefone});
    } catch { return res.status(500).json({erro:'Não foi possível consultar contato'}); }
  }
  if (path.startsWith('/admin/')) {
    try { return await administrar(getFirestore(), usuario.uid, path, req, res); }
    catch (e) { console.error('Falha administrativa', e.code || 'unknown'); return res.status(500).json({erro:'Falha administrativa'}); }
  }
  if (path !== '/dashboard/resumo' || req.method !== 'GET') return res.status(404).json({erro:'Rota inexistente'});
  const filtro = {};
  for (const chave of ['inicio','fim','especie','localizacao']) {
    const v = req.query[chave];
    if (v === undefined) continue;
    if (typeof v !== 'string' || v.length > 120) return res.status(400).json({erro:'Filtro inválido'});
    if (['inicio','fim'].includes(chave) && (!/^\d{4}-\d{2}-\d{2}$/.test(v) || !Number.isFinite(Date.parse(v)) || new Date(v).toISOString().slice(0,10) !== v)) return res.status(400).json({erro:'Data inválida'});
    filtro[chave] = v;
  }
  if (filtro.inicio && filtro.fim && filtro.inicio > filtro.fim) return res.status(400).json({erro:'Período inválido'});
  try {
    const db = getFirestore();
    const [a,u,s,arquivados,eventos] = await Promise.all([
      db.collection('animais').select('especie','adotado','criadoEm','adotadoEm','localizacao','statusSaude','genero').get(),
      db.collection('usuarios').select('tipo','tipoAnunciante').get(),
      db.collection('solicitacoesAdocao').select('status').get(),
      db.collection('animaisArquivados').select('especie','adotado','criadoEm','adotadoEm','localizacao','statusSaude','genero','arquivadoEm').get(),
      db.collection('historicoAdocoes').select('acao','especie','ocorridoEm').get(),
    ]);
    return res.json({...calcular([...a.docs,...arquivados.docs].map(d=>d.data()),u.docs.map(d=>d.data()),s.docs.map(d=>d.data()),filtro), transicoes:contarTransicoes(eventos.docs.map(d=>d.data()),filtro)});
  } catch (erro) {
    console.error('Falha ao calcular indicadores', erro.code || 'unknown');
    return res.status(500).json({erro:'Não foi possível consultar indicadores'});
  }
};
}
module.exports = { criarApi };
