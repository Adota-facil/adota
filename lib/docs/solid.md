# Adequação SOLID — primeira etapa

- SRP: preparação de foto retirada do HomeController; persistência de perfil e avaliações retirada do PerfilPetController.
- OCP/DIP: preparação, envio de fotos, leitura de perfil e avaliações substituíveis por abstrações; implementações padrão preservadas.
- ISP: interfaces pequenas para leitura de perfil e avaliações; interfaces de animais e controladores existentes preservadas.
- LSP: a substituição deve respeitar contratos de visibilidade e autorização. A consulta pública e a consulta de anúncios próprios não são semanticamente equivalentes; não alterar essa política nesta etapa. Ainda requer separar contratos e testes de equivalência entre Firebase e API.
- Pendências: separar integralmente estado do catálogo e operações de cadastro; remover dependências de SDK dos demais controladores e contratos; revisar serviços de mídia e testes de contrato. Não constitui certificação de conformidade integral.
- Nenhuma alteração de schema, regras, infraestrutura, telas ou dados reais. Validar CI antes de merge.
