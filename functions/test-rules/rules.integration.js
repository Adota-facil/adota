const assert = require('node:assert/strict');
const {before,after,beforeEach,test} = require('node:test');
const {readFileSync} = require('node:fs');
const {initializeTestEnvironment,assertFails,assertSucceeds} = require('@firebase/rules-unit-testing');
const {doc,setDoc,updateDoc,deleteDoc,deleteField,writeBatch,serverTimestamp,getDoc,getDocs,collection,query,where,Timestamp} = require('firebase/firestore');
const {ref,uploadBytes} = require('firebase/storage');
let env;
const animal = {anuncianteId:'dono',nome:'Boby',especie:'Cachorro',adotado:false,criadoEm:Timestamp.fromMillis(1000)};
before(async()=>{
  env=await initializeTestEnvironment({
    projectId:'demo-adota-facil',
    firestore:{rules:readFileSync('../firestore.rules','utf8')},
    storage:{rules:readFileSync('../storage.rules','utf8')},
  });
});
after(async()=>{if(env)await env.cleanup();});
beforeEach(async()=>{
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async ctx=>{
    const db=ctx.firestore();
    await setDoc(doc(db,'usuarios','dono'),{tipo:'anunciante',email:'dono@example.test'});
    await setDoc(doc(db,'usuarios','outro'),{tipo:'adotante',email:'outro@example.test'});
    await setDoc(doc(db,'usuarios','bloqueado'),{tipo:'anunciante',bloqueado:true});
    await setDoc(doc(db,'animais','pet'),animal);
  });
});
test('perfil privado e impossibilidade de autoatribuir admin ou desbloqueio',async()=>{
  const outro=env.authenticatedContext('outro').firestore();
  await assertFails(getDoc(doc(outro,'usuarios','dono')));
  await assertFails(updateDoc(doc(outro,'usuarios','outro'),{admin:true}));
  await assertFails(deleteDoc(doc(outro,'usuarios','outro')));
  const novo=env.authenticatedContext('novo',{email:'novo@example.test'}).firestore();
  await assertFails(setDoc(doc(novo,'usuarios','novo'),{tipo:'adotante',email:'falso@example.test'}));
  await assertSucceeds(setDoc(doc(novo,'usuarios','novo'),{tipo:'adotante',email:'novo@example.test'}));
  await assertSucceeds(updateDoc(doc(outro,'usuarios','outro'),{nome:'Novo nome'}));
  const bloqueado=env.authenticatedContext('bloqueado').firestore();
  await assertFails(updateDoc(doc(bloqueado,'usuarios','bloqueado'),{bloqueado:false}));
});
test('somente proprietario registra adocao com data real',async()=>{
  const outro=env.authenticatedContext('outro').firestore();
  const dono=env.authenticatedContext('dono').firestore();
  await assertFails(updateDoc(doc(outro,'animais','pet'),{adotado:true,adotadoEm:serverTimestamp()}));
  await assertFails(updateDoc(doc(dono,'animais','pet'),{adotado:true,adotadoEm:Timestamp.fromMillis(42)}));
  const pet=doc(dono,'animais','pet');
  await assertSucceeds(updateDoc(pet,{adotado:true,adotadoEm:serverTimestamp()}));
  await assertFails(updateDoc(pet,{adotado:false}));
  await assertSucceeds(updateDoc(pet,{adotado:false,adotadoEm:deleteField(),atualizadoEm:serverTimestamp()}));
  const reaberto=(await getDoc(pet)).data();
  assert.equal(reaberto.adotado,false);
  assert.equal(Object.hasOwn(reaberto,'adotadoEm'),false);
});
test('remocao exige arquivamento atomico',async()=>{
  const db=env.authenticatedContext('dono').firestore();
  await assertFails(deleteDoc(doc(db,'animais','pet')));
  const batch=writeBatch(db);
  batch.set(doc(db,'animaisArquivados','pet'),{...animal,arquivadoEm:serverTimestamp()});
  batch.delete(doc(db,'animais','pet'));
  await assertSucceeds(batch.commit());
});
test('storage restringe upload ao proprietario',async()=>{
  const bytes=new Uint8Array([255,216,255,217]);
  const dono=env.authenticatedContext('dono').storage();
  const outro=env.authenticatedContext('outro').storage();
  await assertFails(uploadBytes(ref(outro,'pets/dono/pet/foto.jpg'),bytes,{contentType:'image/jpeg'}));
  await assertSucceeds(uploadBytes(ref(dono,'pets/dono/pet/foto.jpg'),bytes,{contentType:'image/jpeg'}));
});

test('gravações do catálogo público aceitam apenas campos do anúncio',async()=>{
  const db=env.authenticatedContext('dono').firestore();
  const novo={...animal,criadoEm:serverTimestamp()};
  await assertFails(setDoc(doc(db,'animais','novo'),{...novo,telefone:'contato privado'}));
  await assertSucceeds(setDoc(doc(db,'animais','novo'),novo));
  await assertFails(setDoc(doc(db,'animais','outro-novo'),{...novo,nome:[] }));
  await assertFails(updateDoc(doc(db,'animais','pet'),{fotos:[false]}));
  await assertFails(updateDoc(doc(db,'animais','pet'),{descricao:'x'.repeat(5001)}));
  await assertFails(updateDoc(doc(db,'animais','pet'),{email:'dono@example.test'}));
  await env.withSecurityRulesDisabled(async ctx=>{
    await updateDoc(doc(ctx.firestore(),'animais','pet'),{campoLegado:true,idade:42});
  });
  await assertSucceeds(updateDoc(doc(db,'animais','pet'),{nome:'Nome atualizado'}));
});

test('perfil em exclusao nao pode escrever no Firestore nem no Storage',async()=>{
  await env.withSecurityRulesDisabled(async ctx=>{
    await updateDoc(doc(ctx.firestore(),'usuarios','dono'),{exclusaoPendente:true});
  });
  const dono=env.authenticatedContext('dono');
  await assertFails(updateDoc(doc(dono.firestore(),'usuarios','dono'),{nome:'Alterado'}));
  await assertFails(updateDoc(doc(dono.firestore(),'animais','pet'),{nome:'Alterado'}));
  await assertFails(uploadBytes(ref(dono.storage(),'pets/dono/pet/bloqueado.jpg'),new Uint8Array([255,216,255,217]),{contentType:'image/jpeg'}));
  await assertFails(uploadBytes(ref(dono.storage(),'usuarios/dono/bloqueado.jpg'),new Uint8Array([255,216,255,217]),{contentType:'image/jpeg'}));
});
test('favoritos e dados privados permanecem isolados por conta',async()=>{
  const dono=env.authenticatedContext('dono').firestore();
  const outro=env.authenticatedContext('outro').firestore();
  await assertSucceeds(updateDoc(doc(dono,'usuarios','dono'),{favoritos:['pet']}));
  await assertFails(updateDoc(doc(outro,'usuarios','dono'),{favoritos:[]}));
  await assertFails(getDoc(doc(outro,'usuarios','dono')));
  await assertSucceeds(updateDoc(doc(dono,'usuarios','dono'),{favoritos:[]}));
});

test('foto privada de perfil é substituída apenas pelo titular e tem limite', async () => {
  const titular = env.authenticatedContext('dono').firestore();
  const terceiro = env.authenticatedContext('outro').firestore();
  const admin = env.authenticatedContext('admin', {admin:true}).firestore();
  const perfil = doc(titular, 'usuarios', 'dono');
  await assertSucceeds(updateDoc(perfil, {fotoBase64:'YWJj', fotoUrl:''}));
  await assertFails(getDoc(doc(terceiro, 'usuarios', 'dono')));
  await assertFails(getDoc(doc(admin, 'usuarios', 'dono')));
  await assertFails(updateDoc(doc(terceiro, 'usuarios', 'dono'), {fotoBase64:'ZGVm'}));
  await assertFails(updateDoc(perfil, {fotoBase64:'a'.repeat(819201)}));
  await assertSucceeds(updateDoc(perfil, {fotoBase64:'ZGVm', fotoUrl:''}));
  assert.equal((await getDoc(perfil)).data().fotoBase64, 'ZGVm');
});

test('perfil aceita apenas o e-mail que o Firebase Auth confirmou', async () => {
  const email = 'novo-dono@example.test';
  const semVerificacao = env.authenticatedContext('dono', {
    email, email_verified: false,
  }).firestore();
  await assertFails(updateDoc(doc(semVerificacao, 'usuarios', 'dono'), {email}));

  const verificado = env.authenticatedContext('dono', {
    email, email_verified: true,
  }).firestore();
  const perfil = doc(verificado, 'usuarios', 'dono');
  await assertFails(updateDoc(perfil, {email: 'terceiro@example.test'}));
  await assertSucceeds(updateDoc(perfil, {email}));
  assert.equal((await getDoc(perfil)).data().email, email);
});


test('animal adotado fica privado ao tutor e administrador',async()=>{
  const dono=env.authenticatedContext('dono').firestore();
  const outro=env.authenticatedContext('outro').firestore();
  const publico=env.unauthenticatedContext().firestore();
  const adm=env.authenticatedContext('admin',{admin:true}).firestore();
  await assertSucceeds(getDoc(doc(publico,'animais','pet')));
  await assertSucceeds(updateDoc(doc(dono,'animais','pet'),{adotado:true,adotadoEm:serverTimestamp()}));
  await assertFails(getDoc(doc(publico,'animais','pet')));
  await assertFails(getDoc(doc(outro,'animais','pet')));
  await assertFails(getDocs(collection(publico,'animais')));
  assert.equal((await assertSucceeds(getDocs(query(collection(publico,'animais'),where('adotado','==',false))))).size,0);
  assert.equal((await assertSucceeds(getDocs(query(collection(dono,'animais'),where('anuncianteId','==','dono'))))).size,1);
  await assertSucceeds(getDoc(doc(adm,'animais','pet')));
  await assertSucceeds(updateDoc(doc(dono,'animais','pet'),{adotado:false,adotadoEm:deleteField(),atualizadoEm:serverTimestamp()}));
  assert.equal((await assertSucceeds(getDocs(query(collection(publico,'animais'),where('adotado','==',false))))).size,1);
});
