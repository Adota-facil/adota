# SOLID — segunda etapa

Cadastro e edição têm controlador de operações independente, com HomeController como fachada compatível com as telas. Destinos de upload API e Firebase implementam a mesma abstração; seleção padrão e validações de sessão preservadas. Contrato de paginação encerra com cursor nulo no Firebase e rejeita cursor de outra implementação nos dois adaptadores. Testes cobrem destino injetado, titularidade, compensação de falha e cursor inválido.

A etapa inicial foi complementada com o desacoplamento de autenticação, perfil e consultas, descrito abaixo. Nenhuma alteração de regras ou dados de produção. Validar CI antes de integração.

## Complemento
- Autenticação: contrato sem SDK, mapeamento de credenciais e falhas na infraestrutura; perfil separa apresentação e persistência.
- Consultas: contratos públicos e próprios separados; catálogo público exclui adotados; anúncios próprios exigem titular e incluem adotados; API e Firestore aplicam a mesma política e rejeitam cursores incompatíveis. Perfil público permanece na API por padrão; alternativa Firestore usa índice existente. Sem mudança nas regras.
- Testes: contrato de titularidade, filtragem, adaptador HTTP simulado, login Google e edição de foto sem Firebase. A equivalência integral em produção ainda requer homologação em emulador/dispositivo; não constitui certificação automática de todos os usos de SOLID.

## Homologação dos contratos
- Comparação sobre o mesmo conjunto sintético no Firestore e API Python, usando emuladores: 27 anúncios públicos, um adotado e um de outro titular. Confere paginação, cursor terminal, visibilidade, autorização e isolamento. A execução ocorre no CI existente, não em produção.
- A validação de dispositivo físico, latência e serviços reais continua fora do escopo dos testes automatizados. As evidências não constituem certificação universal de SOLID.
