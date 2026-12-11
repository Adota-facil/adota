# SOLID — segunda etapa

Cadastro e edição têm controlador de operações independente, com HomeController como fachada compatível com as telas. Destinos de upload API e Firebase implementam a mesma abstração; seleção padrão e validações de sessão preservadas. Contrato de paginação encerra com cursor nulo no Firebase e rejeita cursor de outra implementação nos dois adaptadores. Testes cobrem destino injetado, titularidade, compensação de falha e cursor inválido.

Ainda não é certificação de SOLID integral: AuthController usa tipos Firebase e PerfilUsuarioController coordena interface; separar contratos de catálogo público e anúncios próprios exige migração coordenada dos consumidores e testes de autorização. Nenhuma alteração de regras ou dados. Validar CI antes de integração.

## Complemento
- Autenticação: contrato sem SDK, mapeamento de credenciais e falhas na infraestrutura; perfil separa apresentação e persistência.
- Consultas: contratos públicos e próprios separados; catálogo público exclui adotados; anúncios próprios exigem titular e incluem adotados; API e Firestore aplicam a mesma política e rejeitam cursores incompatíveis. Perfil público permanece na API por padrão; alternativa Firestore usa índice existente. Sem mudança nas regras.
- Testes: contrato de titularidade, filtragem, adaptador HTTP simulado, login Google e edição de foto sem Firebase. A equivalência integral em produção ainda requer homologação em emulador/dispositivo; não constitui certificação automática de todos os usos de SOLID.
