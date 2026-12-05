const { onRequest } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { criarApi } = require('./api');
const { documentacao } = require('./docs');
const { administrar } = require('./admin');
const demo = process.env.FUNCTIONS_EMULATOR === 'true' && process.env.GCLOUD_PROJECT === 'demo-adota-facil';
initializeApp(demo ? {storageBucket:'demo-adota-facil.appspot.com'} : undefined);

const handler = criarApi({getAuth,getFirestore,administrar});
exports.api = onRequest({ region: 'southamerica-east1', cors: true, maxInstances: 5 }, (req,res) => documentacao(req,res) ? undefined : handler(req,res));

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { getMessaging } = require('firebase-admin/messaging');
exports.notificarNovoAnimal = onDocumentCreated({document:'animais/{animalId}',region:'southamerica-east1'}, async event => {
  const animal = event.data?.data();
  if (!animal || animal.adotado === true || animal.notificacaoViaApi === true ||
      process.env.FUNCTIONS_EMULATOR === 'true') return;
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

const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { eventoAdocao } = require('./historico');
exports.registrarHistoricoAdocao = onDocumentUpdated({document:'animais/{animalId}',region:'southamerica-east1',retry:true}, async event => {
  const registro=eventoAdocao(event.data?.before.data(),event.data?.after.data(),event.id,event.time);
  if(!registro)return;
  // ID determinístico torna a execução idempotente mesmo quando o evento é reenviado.
  await getFirestore().collection('historicoAdocoes').doc(registro.id).set(registro.dados);
});
