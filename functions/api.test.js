const { test } = require('node:test');
const assert = require('node:assert/strict');
const { criarApi } = require('./api');
const db = {collection:()=>({select:()=>({get:async()=>({docs:[]})})})};
const api = criarApi({
  getAuth:()=>({verifyIdToken:async(token,revogado)=>{
    assert.equal(revogado,true);
    if (token === 'invalido') throw Error('invalid');
    return {uid:'teste',admin:token === 'admin'};
  }}),
  getFirestore:()=>db,
  administrar:async(_db,_uid,_path,_req,res)=>res.json({itens:[]}),
});
async function chamar(path,token,query={},method='GET') {
  let status=200,body;
  const res={set(){},status(v){status=v;return this;},json(v){body=v;return this;}};
  await api({path,method,query,get:()=>token ? 'Bearer '+token : undefined},res);
  return {status,body};
}
test('health publico',async()=>assert.equal((await chamar('/health')).status,200));
test('dashboard exige autenticacao e privilegio',async()=>{
  assert.equal((await chamar('/dashboard/resumo')).status,401);
  assert.equal((await chamar('/dashboard/resumo','invalido')).status,401);
  assert.equal((await chamar('/dashboard/resumo','comum')).status,403);
  assert.equal((await chamar('/admin/usuarios','comum')).status,403);
});
test('valida filtros e metodos',async()=>{
  assert.equal((await chamar('/dashboard/resumo','admin',{inicio:'2026-02-30'})).status,400);
  assert.equal((await chamar('/dashboard/resumo','admin',{inicio:'2026-02-01',fim:'2026-01-01'})).status,400);
  assert.equal((await chamar('/dashboard/resumo','admin',{},'POST')).status,404);
});
test('administrador consulta resumo e listagens',async()=>{
  const r=await chamar('/dashboard/resumo','admin');
  assert.equal(r.status,200);
  assert.equal(r.body.totalAnimais,0);
  assert.equal((await chamar('/admin/usuarios','admin')).status,200);
});
