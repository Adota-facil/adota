const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { getAuth } = require('firebase-admin/auth');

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
  const campos = ['especie','genero','statusSaude','adotado','criadoEm','adotadoEm','localizacao'];
  return Object.fromEntries(campos.filter(c => a[c] !== undefined).map(c => [c,a[c]]));
}

async function limparConta(uid) {
  const db = getFirestore();
  const bucket = getStorage().bucket();
  await bucket.deleteFiles({prefix:'usuarios/'+uid+'/'});
  await bucket.deleteFiles({prefix:'pets/'+uid+'/'});
  for (const colecao of ['animais','animaisArquivados']) {
    while (true) {
      const docs = await db.collection(colecao).where('anuncianteId','==',uid).limit(100).get();
      if (docs.empty) break;
      for (const doc of docs.docs) {
        await bucket.deleteFiles({prefix:'pets/'+doc.id+'/'});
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
