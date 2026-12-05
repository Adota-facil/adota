const {test}=require('node:test');
const assert=require('node:assert/strict');
const {decodificar,plano}=require('./scripts/migrar-fotos');
const foto=Buffer.from([255,216,255,224,0,0,0,0,0,0,255,217]).toString('base64');
test('planeja imagens sem alterar dados',()=>{
  const p=plano('animais','pet',{anuncianteId:'dono',fotosBase64:[foto]});
  assert.equal(p.pasta,'pets/dono/pet');
  assert.equal(p.imagens[0].tipo,'image/jpeg');
  assert.equal(plano('usuarios','uid',{fotoUrl:'existente'}),null);
});
test('rejeita formato, dono ausente, registros mistos e arquivos privados',()=>{
  assert.throws(()=>decodificar('aaaa'));
  assert.throws(()=>plano('animais','pet',{fotoBase64:foto}));
  assert.throws(()=>plano('usuarios','uid',{fotoBase64:foto,fotoUrl:'existente'}));
  assert.throws(()=>plano('animaisArquivados','pet',{anuncianteId:'uid',fotoBase64:foto}));
});
