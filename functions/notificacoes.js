function mensagemLegada(animal, animalId) {
  if (!animal || animal.adotado === true || animal.notificacaoViaApi === true) return null;
  return {
    topic: 'novos_animais',
    notification: {
      title: 'Novo animal para adoção',
      body: 'Confira os novos anúncios no Adota Fácil.',
    },
    data: {animalId},
  };
}

module.exports = {mensagemLegada};
