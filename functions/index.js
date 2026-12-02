const { onRequest } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { calcular } = require('./indicadores');
const { administrar } = require('./admin');
initializeApp();

exports.api = onRequest({ region: 'southamerica-east1', cors: true, maxInstances: 5 }, async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const path = req.path.replace(/^\/api(?=\/)/, '').replace(/\/$/, '');
  if (path === '/health' && req.method === 'GET') return res.json({status:'ok'});
  const token = /^Bearer (\S+)$/.exec(req.get('Authorization') || '');
  if (!token) return res.status(401).json({erro:'Autenticação necessária'});
  let usuario;
  try { usuario = await getAuth().verifyIdToken(token[1], true); }
  catch { return res.status(401).json({erro:'Token inválido'}); }
  const contato = /^\/animais\/([^/]{1,150})\/contato$/.exec(path);
  if (contato && req.method === 'GET') {
    try {
      if (['.','..'].includes(contato[1])) return res.status(400).json({erro:'Identificador inválido'});
      const db = getFirestore();
      const pet = await db.collection('animais').doc(contato[1]).get();
      const dono = pet.data()?.anuncianteId;
      if (!pet.exists || pet.data()?.adotado === true || !dono) return res.status(404).json({erro:'Animal indisponível'});
      const perfil = (await db.collection('usuarios').doc(dono).get()).data();
      if (!perfil || !['anunciante','ambos'].includes(perfil.tipo)) return res.status(404).json({erro:'Contato indisponível'});
      let telefone = String(perfil.telefone || '').replace(/\D/g,'');
      if (telefone.length === 10 || telefone.length === 11) telefone = '55' + telefone;
      if (!/^55[1-9]\d{9,10}$/.test(telefone)) return res.status(404).json({erro:'Contato indisponível'});
      return res.json({telefone});
    } catch { return res.status(500).json({erro:'Não foi possível consultar contato'}); }
  }
  if (usuario.admin !== true) return res.status(403).json({erro:'Acesso administrativo necessário'});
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
    const [a,u,s,arquivados] = await Promise.all([
      db.collection('animais').select('especie','adotado','criadoEm','adotadoEm','localizacao','statusSaude','genero').get(),
      db.collection('usuarios').select('tipo','tipoAnunciante').get(),
      db.collection('solicitacoesAdocao').select('status').get(),
      db.collection('animaisArquivados').select('especie','adotado','criadoEm','adotadoEm','localizacao','statusSaude','genero','arquivadoEm').get(),
    ]);
    return res.json(calcular([...a.docs,...arquivados.docs].map(d=>d.data()),u.docs.map(d=>d.data()),s.docs.map(d=>d.data()),filtro));
  } catch (erro) {
    console.error('Falha ao calcular indicadores', erro.code || 'unknown');
    return res.status(500).json({erro:'Não foi possível consultar indicadores'});
  }
});

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { getMessaging } = require('firebase-admin/messaging');
exports.notificarNovoAnimal = onDocumentCreated({document:'animais/{animalId}',region:'southamerica-east1'}, async event => {
  const animal = event.data?.data();
  if (!animal || animal.adotado === true) return;
  await getMessaging().send({
    topic:'novos_animais',
    notification:{title:'Novo animal para adoção',body:'Confira os novos anúncios no Adota Fácil.'},
    data:{animalId:event.params.animalId},
  });
});

const functionsV1 = require('firebase-functions/v1');
const { limparConta } = require('./contas');
exports.limparContaExcluida = functionsV1.region('southamerica-east1').runWith({failurePolicy:true,timeoutSeconds:540}).auth.user().onDelete(async usuario => {
  await limparConta(usuario.uid);
});
