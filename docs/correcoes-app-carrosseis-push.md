# Correções de homologação — aplicativo e painel

## Carrosséis
No painel web atual (Next.js), abra **Administração > Carrosséis**. Os grupos principal e secundário são independentes. Cada um aceita até oito imagens JPEG, PNG ou WebP de até 5 MB. Usam Cloudinary existente, com upload normalizado pela API, e registro de inclusão/remoção na auditoria. Retirar uma imagem remove sua referência pública; o arquivo do Cloudinary é preservado. A imagem padrão embutida no app é usada se o grupo estiver vazio ou a API indisponível na primeira consulta. Atualize a tela inicial puxando para baixo ou reabra o app. A rotação automática ocorre quando há duas ou mais imagens.

## Push do chat
Após implantar a nova API Python e validar a permissão da conta de serviço para enviar FCM, configurar `ADOTA_FCM_CHAT=1` no serviço existente. Não alterar ADOTA_FCM (avisos de novos animais) nem a chave de criptografia. O APK precisa da nova versão; em Configurações > Notificações, ativar **Novas mensagens** e aceitar a notificação do sistema. O envio é direcionado aos dispositivos registrados do destinatário após persistir uma mensagem nova. O push não contém texto, remetente ou ID da conversa. O aviso em primeiro plano abre a lista de conversas; em segundo plano ou com app fechado, o sistema mostra a notificação. Permissões revogadas, aparelho sem rede, encerramento forçado pelo sistema/usuário e restrições do fabricante podem impedir a entrega. No iOS exige APNs configurado.

O token é vinculado a uma instalação, renovado ao reabrir o app e expira após 30 dias. No logout tenta desvincular; se a API estiver indisponível tenta invalidar o token local. Não é garantia de entrega, nem recibo de leitura. A API não reenvia uma notificação quando a mesma mensagem é repetida com o mesmo identificador.

## Homologação
- Android: testar em dois aparelhos/contas autorizados, app em primeiro plano, segundo plano, fechado, logout, troca de conta e notificação desativada.
- Carrossel: cadastrar duas imagens em cada grupo, verificar deslize manual, rotação automática e atualização; retirar e conferir fallback. Testar usuário sem claim admin.
- Avaliação: abrir diálogo com teclado e fonte grande; enviar avaliação de teste e ver comentário na página do anúncio e perfil do anunciante.
- Navbar: conferir telas estreitas, escalas de fonte, teclado e navegação por gestos.
- Não executar esses testes com dados reais sem autorização. Nenhum deploy ou APK deve ser publicado antes de validar o Flutter e aprovar a PR.
