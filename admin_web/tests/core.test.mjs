import { test } from 'node:test';
import assert from 'node:assert/strict';
import { adminGroup, recordsFor, actionFor, filtersFrom, requestApi, ApiError } from '../public/core.mjs';

test('adotados: estado booleano exato e filtro local',()=>{
  const rows=[{id:'1',nome:'Lua',adotado:true},{id:'2',nome:'Sol',adotado:false},{id:'3',nome:'Lua',adotado:'true'}];
  assert.equal(adminGroup('adotados'),'animais');
  assert.deepEqual(recordsFor('adotados',rows,'lua').map(x=>x.id),['1']);
});
test('moderação não oferece ações contra administradores ou próprio usuário',()=>{
  const row={id:'user',administrador:false,contaInexistente:false,bloqueado:false};
  assert.equal(actionFor('usuarios',row,'user'),null);
  assert.equal(actionFor('usuarios',{...row,administrador:true},'other'),null);
  assert.equal(actionFor('usuarios',{...row,contaInexistente:true},'other'),null);
  assert.equal(actionFor('usuarios',row,'other').path,'/admin/usuarios/user/bloquear');
  assert.equal(actionFor('animais',{id:'pet',adotado:true},'other'),null);
  assert.equal(actionFor('adotados',{id:'pet',adotado:true},'other'),null);
});
test('filtros rejeitam período invertido',()=>{
  assert.throws(()=>filtersFrom(new Map([['inicio','2026-12-31'],['fim','2026-01-01']])));
  assert.equal(filtersFrom(new Map([['especie','Gato'],['localizacao',' Recife ']])).toString(),'especie=Gato&localizacao=Recife');
});
test('API envia token somente à origem HTTPS e não segue redirecionamentos',async()=>{
  let called=false;
  const fetcher=async(url,options)=>{called=true;assert.equal(url.href,'https://example.invalid/admin/animais?cursor=p');assert.equal(options.headers.Authorization,'Bearer teste');assert.equal(options.redirect,'error');assert.equal(options.cache,'no-store');return new Response(JSON.stringify({itens:[],proximo:null}));};
  await requestApi('https://example.invalid','teste','/admin/animais',{query:new URLSearchParams({cursor:'p'}),fetcher});
  assert.equal(called,true);
  await assert.rejects(requestApi('http://example.invalid','teste','/admin/animais',{fetcher}));
  await assert.rejects(requestApi('https://example.invalid','teste','//other.invalid',{fetcher}));
  await assert.rejects(requestApi('https://example.invalid','', '/admin/animais',{fetcher}),ApiError);
});
test('erro HTTP de autorização não vira sucesso',async()=>{
  await assert.rejects(requestApi('https://example.invalid','teste','/admin/animais',{fetcher:async()=>new Response(JSON.stringify({erro:'Acesso negado'}),{status:403})}),e=>e.status===403);
});
