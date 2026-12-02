const { test } = require('node:test');
const assert = require('node:assert/strict');
const { calcular } = require('./indicadores');
test('contabiliza espécies, adoções e histórico sem inventar datas', () => {
  const resultado = calcular([
    {especie:'Cão',adotado:true,criadoEm:'2026-01-01',adotadoEm:'2026-02-01'},
    {especie:'Gato',adotado:true,criadoEm:'2026-01-01'},
    {especie:'Cachorro',adotado:false,criadoEm:'2026-01-01'},
  ], [{tipo:'ambos'}], [{status:'pendente'}], {}, new Date('2026-07-01'));
  assert.equal(resultado.totalAnimais,3);
  assert.equal(resultado.caes,2);
  assert.equal(resultado.gatos,1);
  assert.equal(resultado.adotados,2);
  assert.equal(resultado.disponiveis,1);
  assert.equal(resultado.adocoesSemData,1);
  assert.equal(resultado.tempoMedioDias,31);
  assert.equal(resultado.aguardando90Dias,1);
  assert.equal(resultado.mensal[1].adotados,1);
  assert.equal(resultado.solicitacoesPendentes,1);
});
test('base vazia e filtro de período', () => {
  assert.equal(calcular([],[],[]).taxaAdocao,0);
  assert.equal(calcular([{especie:'Gato',criadoEm:'2026-01-01'}],[],[],{inicio:'2026-02-01'}).totalAnimais,0);
});
