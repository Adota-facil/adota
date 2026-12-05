const {test}=require('node:test');
const assert=require('node:assert/strict');
const {eventoAdocao,contarTransicoes}=require('./historico');
test('transicoes sao idempotentes e nao incluem identificadores pessoais',()=>{
  const a=eventoAdocao({adotado:false},{adotado:true,especie:'Cachorro',anuncianteId:'privado'},'evento1','2026-12-01');
  assert.equal(a.id,eventoAdocao({adotado:false},{adotado:true,especie:'Cachorro'},'evento1','2026-12-01').id);
  assert.equal(a.dados.acao,'adocao');
  assert.equal(a.dados.anuncianteId,undefined);
  assert.equal(eventoAdocao({adotado:true},{adotado:true},'e','2026-12-01'),null);
  const b=eventoAdocao({adotado:true},{adotado:false,especie:'Cachorro'},'evento2','2026-12-02');
  assert.deepEqual(contarTransicoes([a.dados,b.dados],{especie:'Cão'}),[{mes:'2026-12',adocoes:1,reaberturas:1}]);
});

test('histórico do gatilho ignora a transição já gravada pela API', () => {
  const anterior = {adotado: false};
  const adotado = {adotado: true, historicoAdocaoApiId: 'historico-api'};
  assert.equal(eventoAdocao(anterior, adotado, 'api', '2026-12-01'), null);

  const reaberto = {...adotado, adotado: false};
  assert.equal(eventoAdocao(adotado, reaberto, 'firebase', '2026-12-02').dados.acao, 'reabertura');
});
