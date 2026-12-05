const assert = require('node:assert/strict');
const {test} = require('node:test');
const {mensagemLegada} = require('./notificacoes');

test('gatilho legado só gera anúncio ativo que ainda não pertence à API', () => {
  assert.equal(mensagemLegada(undefined, 'pet'), null);
  assert.equal(mensagemLegada({adotado: true}, 'pet'), null);
  assert.equal(mensagemLegada({adotado: false, notificacaoViaApi: true}, 'pet'), null);
  const legado = mensagemLegada({adotado: false}, 'pet');
  assert.equal(legado.topic, 'novos_animais');
  assert.deepEqual(legado.data, {animalId: 'pet'});
});
