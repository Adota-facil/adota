# Gestão assistida — condições de implantação

- Novos endpoints exigem a claim Firebase admin=true (não concedem claims).
- A criação assistida precisa de permissão IAM firebaseauth.users.create na conta de serviço. Conceder por papel personalizado mínimo somente após aprovação do proprietário. Não requer alterar senhas por ADM, criar admins, alterar e-mail ou conceder firebaseauth.admin.
- Envio de instruções de senha usa Firebase Authentication no cliente. Validar e-mail com conta de teste autorizada.
- Não ativar em produção antes de validar as permissões, os testes e a auditoria. Não usar contas/animais reais para testes de escrita.
- Edição preserva a titularidade, adoção e fotos não substituídas. Fotos substituídas não são apagadas fisicamente; uploads interrompidos podem exigir revisão.
- Auditoria registra operador, alvo, ação, justificativa e campos alterados. Não guarda telefone/e-mail anteriores nem conteúdo do chat.
- Falhas parciais de criação ficam identificadas na auditoria; não repetir cadastro antes de revisar Auth/Firestore.
- Não inclui transferência de tutoria, edição de administradores, avisos automáticos de alteração ou exclusão física de imagens.
