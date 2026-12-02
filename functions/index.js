const { onRequest } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { calcular } = require('./indicadores');
initializeApp();

exports.api = onRequest({ region: 'southamerica-east1', cors: true, maxInstances: 5 }, async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const path = req.path.replace(/^\/api(?=\/)/, '').replace(/\/$/, '');
  if (req.method !== 'GET') return res.status(405).json({erro:'Método não permitido'});
  if (path === '/health') return res.json({status:'ok'});
  if (path !== '/dashboard/resumo') return res.status(404).json({erro:'Rota inexistente'});
  const token = /^Bearer (\S+)$/.exec(req.get('Authorization') || '');
  if (!token) return res.status(401).json({erro:'Autenticação necessária'});
  let usuario;
  try { usuario = await getAuth().verifyIdToken(token[1], true); }
  catch { return res.status(401).json({erro:'Token inválido'}); }
  if (usuario.admin !== true) return res.status(403).json({erro:'Acesso administrativo necessário'});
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
    const [a,u,s] = await Promise.all([
      db.collection('animais').select('especie','adotado','criadoEm','adotadoEm','localizacao','statusSaude').get(),
      db.collection('usuarios').select('tipo').get(),
      db.collection('solicitacoesAdocao').select('status').get(),
    ]);
    return res.json(calcular(a.docs.map(d=>d.data()),u.docs.map(d=>d.data()),s.docs.map(d=>d.data()),filtro));
  } catch (erro) {
    console.error('Falha ao calcular indicadores', erro.code || 'unknown');
    return res.status(500).json({erro:'Não foi possível consultar indicadores'});
  }
});
