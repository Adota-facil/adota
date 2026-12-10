# Adota Fácil — painel administrativo web

Primeira versão funcional, independente do Flutter. Layout responsivo, sem banco adicional, Firebase Authentication com as mesmas contas e claims administrativas, API Python existente. A autenticação fica em memória; dados e tokens não são armazenados no localStorage, sessionStorage ou service workers. Não há cadastro público, Firebase Admin SDK, chave do chat, acesso direto ao Firestore ou tela de conversas privadas.

## Funcionalidades
- Indicadores reais, filtros por período, espécie e localidade, distribuição de espécies e gráficos mensais.
- Registros administrativos paginados, pesquisa nos registros carregados e aba de adotados (filtragem local nas páginas de animais). A contagem global vem do dashboard.
- Moderação de usuários, animais disponíveis e denúncias com confirmação e motivo, somente se a API autorizar. Auditoria de ações existentes. Não há exclusão definitiva de animais.
- A API valida o token Firebase, a claim administrativa e bloqueios. O controle de interface não substitui autorização no servidor.

## Validação local
Na raiz: node --test admin_web/tests/*.test.mjs
Sirva admin_web/public por um servidor HTTP local para inspeção visual. Para login e API reais, é necessário configurar a origem autorizada, HTTPS e as permissões apropriadas. Não testar moderação em contas reais sem autorização. SDK cliente modular com versão fixa na CDN oficial.

## Publicação planejada (não executada)
Usar um site estático separado, preferencialmente Firebase Hosting se houver capacidade no plano gratuito. O arquivo firebase.admin.json usa um alvo explícito admin-web para não substituir o hosting padrão. Antes de implantar, confirme o projeto adota-facil-8c2b9, verifique que o site escolhido não hospeda outro aplicativo e que não haverá cobrança. Configure o alvo no diretório admin_web, com o site dedicado confirmado:
    firebase target:apply hosting admin-web SITE_ID_CONFIRMADO --project adota-facil-8c2b9
    firebase deploy --only hosting:admin-web --config firebase.admin.json --project adota-facil-8c2b9

Adicionar o domínio final às origens autorizadas do Firebase Auth quando necessário. Acrescentar a origem HTTPS exata do painel à variável ADOTA_CORS_ORIGINS no Render sem substituir as origens existentes. Não usar wildcard. Essa alteração exige deploy e deve ocorrer depois da ativação do chat, em coordenação com o Work. Manter as demais variáveis, chaves, Firebase e APK intactos.

Homologar login de administrador, rejeição de usuário comum, revogação/bloqueio, expiração da sessão, paginação, filtros e auditoria em ambiente autorizado. Verificar a política CSP e a comunicação com os serviços Firebase no navegador real. Confirmar a disponibilidade das rotas e que o modo somente leitura não foi desabilitado antes da validação de segurança. Não habilitar escrita apenas para testar o painel.
