const { FieldValue, FieldPath } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

async function listar(db, colecao, campos, req, res) {
  const cursor = req.query.cursor;
  if (cursor !== undefined && (typeof cursor !== 'string' || cursor.length > 150 || cursor.includes('/'))) {
    return res.status(400).json({erro:'Cursor inválido'});
  }
  let q = db.collection(colecao).select(...campos).orderBy(FieldPath.documentId()).limit(51);
  if (cursor) q = q.startAfter(cursor);
  const snap = await q.get();
  const docs = snap.docs.slice(0,50);
  let itens = docs.map(d=>({id:d.id,...d.data()}));
  if (colecao === 'usuarios' && itens.length) {
    const contas = await getAuth().getUsers(itens.map(u=>({uid:u.id})));
    const mapa = new Map(contas.users.map(u=>[u.uid,u]));
    itens = itens.map(u=>({
      ...u, bloqueado:u.bloqueado === true || mapa.get(u.id)?.disabled === true,
      administrador:mapa.get(u.id)?.customClaims?.admin === true,
      contaInexistente:!mapa.has(u.id),
    }));
  }
  return res.json({itens, proximo:snap.size > 50 ? docs.at(-1).id : null});
}

async function administrar(db, uid, path, req, res) {
  if (req.method === 'GET') {
    if (path === '/admin/usuarios') return listar(db,'usuarios',['nome','tipo','cidade','estado','bloqueado'],req,res);
    if (path === '/admin/animais') return listar(db,'animais',['nome','especie','adotado','localizacao'],req,res);
    if (path === '/admin/denuncias') return listar(db,'denuncias',['animalId','motivo','status','criadoEm'],req,res);
    if (path === '/admin/auditoria') return listar(db,'auditoriaAdmin',['acao','alvoId','motivo','adminId','criadoEm','status'],req,res);
  }
  const alvoUsuario = /^\/admin\/usuarios\/([^/]{1,128})\/(bloquear|desbloquear)$/.exec(path);
  if (req.method === 'POST' && alvoUsuario) {
    const [,id,acao] = alvoUsuario;
    const motivo = req.body?.motivo;
    if (id === uid || ['.','..'].includes(id)) return res.status(403).json({erro:'Ação não permitida'});
    if (typeof motivo !== 'string' || motivo.trim().length < 5 || motivo.length > 500) return res.status(400).json({erro:'Informe o motivo'});
    const auth = getAuth();
    const usuario = await auth.getUser(id);
    if (usuario.customClaims?.admin === true) return res.status(403).json({erro:'Administradores não podem ser bloqueados por esta rota'});
    const perfil = db.collection('usuarios').doc(id);
    if (!(await perfil.get()).exists) return res.status(404).json({erro:'Perfil inexistente'});
    const bloquear = acao === 'bloquear';
    const auditoria = await db.collection('auditoriaAdmin').add({acao,alvoId:id,adminId:uid,motivo:motivo.trim(),status:'pendente',criadoEm:FieldValue.serverTimestamp()});
    try {
      if (bloquear) await perfil.update({bloqueado:true});
      await auth.updateUser(id,{disabled:bloquear});
      if (bloquear) await auth.revokeRefreshTokens(id);
      else await perfil.update({bloqueado:false});
      await auditoria.update({status:'concluida',concluidoEm:FieldValue.serverTimestamp()});
      return res.json({status:'ok'});
    } catch (e) {
      await auditoria.update({status:'falha'});
      throw e;
    }
  }
  const alvo = /^\/admin\/(denuncias|animais)\/([^/]{1,150})\/(resolver|arquivar)$/.exec(path);
  if (req.method !== 'POST' || !alvo) return res.status(404).json({erro:'Rota inexistente'});
  const [,colecao,id,acao] = alvo;
  if (id === '.' || id === '..') return res.status(400).json({erro:'Identificador inválido'});
  if (!((colecao === 'denuncias' && acao === 'resolver') || (colecao === 'animais' && acao === 'arquivar'))) return res.status(404).json({erro:'Rota inexistente'});
  const motivo = req.body?.motivo;
  if (typeof motivo !== 'string' || motivo.trim().length < 5 || motivo.length > 500) return res.status(400).json({erro:'Informe o motivo da ação'});
  const ref = db.collection(colecao).doc(id);
  const auditoria = db.collection('auditoriaAdmin').doc();
  const efetuado = await db.runTransaction(async t => {
    const snap = await t.get(ref);
    if (!snap.exists) return false;
    if (acao === 'resolver') {
      if (snap.data().status !== 'pendente') return false;
      t.update(ref,{status:'resolvida',resolvidoEm:FieldValue.serverTimestamp()});
    } else {
      const arquivado = db.collection('animaisArquivados').doc(id);
      t.create(arquivado,{...snap.data(),arquivadoEm:FieldValue.serverTimestamp(),motivoArquivamento:motivo.trim()});
      t.delete(ref);
    }
    t.create(auditoria,{acao,alvoId:id,motivo:motivo.trim(),adminId:uid,criadoEm:FieldValue.serverTimestamp()});
    return true;
  });
  return efetuado ? res.json({status:'ok'}) : res.status(409).json({erro:'Registro indisponível para essa ação'});
}
module.exports = { administrar };
