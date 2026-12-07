const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');

async function removerPorConsulta(db, colecao, campo, uid) {
  while (true) {
    const docs = await db.collection(colecao).where(campo,'==',uid).limit(200).get();
    if (docs.empty) return;
    const lote = db.batch();
    for (const doc of docs.docs) lote.delete(doc.ref);
    await lote.commit();
  }
}

function preservarEstatistica(a) {
  const campos = ['especie','genero','statusSaude','adotado','criadoEm','adotadoEm'];
  return Object.fromEntries(campos.filter(c => a[c] !== undefined).map(c => [c,a[c]]));
}

async function removerFotos(bucket, prefix, profundidade) {
  let consulta = {prefix, autoPaginate:false, maxResults:200};
  do {
    const [arquivos, proxima] = await bucket.getFiles(consulta);
    for (const arquivo of arquivos) {
      if (arquivo.name.split('/').length === profundidade) {
        await arquivo.delete({ignoreNotFound:true});
      }
    }
    consulta = proxima;
  } while (consulta);
}

async function limparConta(uid) {
  const db = getFirestore();
  await db.collection('usuarios').doc(uid).set({exclusaoPendente:true},{merge:true});
  while (true) {
    const conversas = await db.collection('conversasAdocao').where('participantes','array-contains',uid).limit(25).get();
    if (conversas.empty) break;
    for (const doc of conversas.docs) await db.recursiveDelete(doc.ref);
  }
  const bucket = getStorage().bucket();
  await removerFotos(bucket,'usuarios/'+uid+'/',3);
  await removerFotos(bucket,'pets/'+uid+'/',4);
  for (const colecao of ['animais','animaisArquivados']) {
    while (true) {
      const docs = await db.collection(colecao).where('anuncianteId','==',uid).limit(100).get();
      if (docs.empty) break;
      for (const doc of docs.docs) {
        await removerFotos(bucket,'pets/'+doc.id+'/',3);
        const arquivo = db.collection('animaisArquivados').doc(doc.id);
        await db.runTransaction(async t => {
          const atual = await t.get(doc.ref);
          if (!atual.exists || atual.data().anuncianteId !== uid) return;
          const a = atual.data();
          t.set(arquivo,{...preservarEstatistica(a),arquivadoEm:a.arquivadoEm ?? FieldValue.serverTimestamp()});
          if (colecao === 'animais') t.delete(doc.ref);
        });
      }
    }
  }
  for (const [colecao,campo] of [
    ['solicitacoesAdocao','adotanteId'],['solicitacoesAdocao','anuncianteId'],
    ['avaliacoes','avaliadorId'],['avaliacoes','anuncianteId'],['denuncias','autorId'],
  ]) await removerPorConsulta(db,colecao,campo,uid);
  await db.collection('usuarios').doc(uid).delete();
}

module.exports = { limparConta };
