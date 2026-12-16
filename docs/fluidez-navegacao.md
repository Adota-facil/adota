# Fluidez da navegação

Reaproveita os ajustes úteis da PR #52 sobre a main atual: busca só após concluir o gesto, estado preservado das abas, banner único sem carrossel concorrente, rodapé com altura animada real e miniaturas sem spinners individuais. Atualização manual e invalidação de cache permanecem disponíveis.

Testes de widget com dados fictícios verificam gestos cancelados, transição, contagem de consultas, rolagem e área de navegação de 0 e 48 px lógicos. Esses testes não medem FPS nem substituem teste de desempenho em aparelho Android físico. Não modifica dados nem infraestrutura.
