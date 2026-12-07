# API Python do Adota Fácil

A API FastAPI usa o Firestore e o Firebase Authentication que já existem. As rotas estão em `adota/main.py`, a autorização e os indicadores em `adota/servicos.py` e as operações de persistência em `adota/repositorios.py`.

## Executar localmente com dados fictícios

Na raiz do repositório, instale os requisitos e inicie os emuladores.

```sh
python -m pip install -r api_python/requirements-dev.txt
npm --prefix functions install --ignore-scripts
npx --prefix functions firebase-tools emulators:start --project demo-adota-facil --only auth,firestore
```

Em outro terminal PowerShell, execute:

```powershell
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
python -m uvicorn adota.main:app --app-dir api_python --host 0.0.0.0 --port 8000
```

Abra `http://localhost:8000/docs` para consultar e testar os endpoints. O APK histórico de emulador usa `10.0.2.2:8000` no emulador Android. As fotos de demonstração ficam em disco na pasta `media-demo` do processo, ou no diretório definido em `ADOTA_MEDIA_DEMO`. Use `ADOTA_DEMO_MEDIA_URL` para ajustar a origem retornada em testes locais fora do Android.

Para executar os testes unitários, rode `python -m pytest -q` dentro de `api_python`. Para executar também a integração, defina `ADOTA_INTEGRACAO=1` com os dois emuladores em execução e rode o mesmo comando. O CI separa os testes unitários da execução emulada.

## Publicação após homologação

Para uma hospedagem externa, configure `ADOTA_FIREBASE_PROJECT=adota-facil-8c2b9` e as credenciais Google de menor privilégio compatível com Firestore e as operações administrativas de Authentication. Use o painel seguro da hospedagem e mantenha credenciais fora do repositório. Configure também `CLOUDINARY_URL` na hospedagem e `ADOTA_CORS_ORIGINS` com as origens permitidas se houver app web.

O arquivo `render.yaml` configura um serviço gratuito na branch `feature/refatoracao-dashboard`, com deploy automático desativado e modo somente leitura. Para o primeiro deploy, adicione `adota-firebase.json` como arquivo secreto na hospedagem. Confira a origem HTTPS e consulte `/health` e `/animais` antes de habilitar escritas. As rotas de cadastro, edição, adoção, upload e exclusão ficam bloqueadas enquanto `ADOTA_SOMENTE_LEITURA=1`.

Na configuração manual do Render, o diretório raiz é `api_python`, o comando de build é `pip install -r requirements.txt` e o de execução é `uvicorn adota.main:app --host 0.0.0.0 --port $PORT`. Configure `/health` para a verificação de disponibilidade.

Para uma compilação Flutter conectada à API externa, use `--dart-define=ADOTA_API_PYTHON=true` e `--dart-define=ADOTA_API_URL=https://ENDERECO-DA-API`. A versão anterior permanece selecionável durante a homologação. Faça a troca das rotas e dos gatilhos de adoção de forma coordenada para evitar registros de histórico duplicados. Apps antigos que escrevem diretamente no Firestore precisam ser considerados no corte.

Somente após o merge aprovado na main, no Windows, execute `./api_python/gerar_apk_homologacao.ps1 -ApiUrl https://ENDERECO-DA-API` a partir da raiz para gerar o APK de teste em aparelho físico. O script confere a configuração Android do Firebase e usa a origem HTTPS informada.

Para validar as notificações, mantenha `ADOTA_FCM=0` durante a homologação pública inicial. Após aprovar a mudança, use `ADOTA_FCM=1` para notificar os inscritos em `novos_animais` depois de cadastrar um anúncio pela API Python. Se o gatilho antigo `notificarNovoAnimal` estiver implantado, publique primeiro a versão que ignora anúncios marcados pela API e confirme a transição em um projeto de teste. Falhas no FCM são registradas e o anúncio permanece salvo.

O endpoint público de mídia exige o identificador do anúncio. Fotos novas de perfil usam o documento privado do titular no Firestore. Coordene a atualização de clientes antigos que enviavam fotos de perfil pelo endpoint anterior. As fotos legadas continuam referenciadas no Firestore. A exclusão pela API limpa a mídia registrada no Cloudinary e anonimiza os dados vinculados. Objetos antigos do Firebase Storage dependem de inventário e procedimento de limpeza próprio. As regras do Firestore devem ser homologadas e publicadas junto à versão aprovada para bloquear escritas de clientes antigos durante a exclusão de conta. Nunca exponha chaves administrativas no app.

## Política de compilação durante a revisão

O GitHub Actions executa os testes e auditorias sem gerar APK. A produção de um novo APK fica para uma etapa explícita após o merge na main. O serviço Render de homologação deve continuar em modo somente leitura e com FCM desativado até a autorização da equipe para a transição.


## Migração Cloudinary de fotografias existentes

Execute o procedimento em estação administrativa autorizada, com ADC para
o projeto e credencial Cloudinary dedicadas. O serviço público somente leitura
continua separado. A simulação consulta as contas do Authentication e os perfis
para confirmar o vínculo do UID e relata os motivos de revisão sem exibir
fotos nem informações pessoais. Use o projeto explícito no ambiente.

    python -m adota.migrar_cloudinary --limit 100

Para preparar o backup, configure a chave Fernet ADOTA_BACKUP_KEY por
um gerenciador de segredos. Mantenha a chave em local separado do arquivo.
Escolha uma pasta privada fora do Git, com acesso restrito à equipe e uma
cópia independente em armazenamento durável sob controle da equipe.

    python -m adota.migrar_cloudinary --prepare-backup --confirm adota-facil-8c2b9 --backup lote-001.enc --limit 100
    python -m adota.migrar_cloudinary --verify-backup --confirm adota-facil-8c2b9 --backup lote-001.enc

Confira os totais com a simulação, valide os hashes da segunda cópia e teste
a restauração dos campos com um lote sintético em Firestore emulado. Registre
quem verificou a cópia e onde está a chave de recuperação antes de aplicar.
O arquivo guarda a existência de cada campo original, o UID, a revisão
do documento e os hashes de todas as fotos elegíveis.

    python -m adota.migrar_cloudinary --apply --confirm adota-facil-8c2b9 --backup lote-001.enc --limit 100

Use os mesmos limites e cursor da preparação. A aplicação aborta antes do
primeiro upload se o lote não coincidir com o backup autenticado. Cada foto
usa identificador determinístico e upload sem sobrescrita. O programa compara
os bytes baixados com o original antes de confirmar URLs e mídia na mesma
transação do Firestore, com checagem da revisão do anúncio e do perfil.
Os campos Base64 permanecem no Firestore. O catálogo da API entrega as URLs
para cópias confirmadas, reduzindo o tamanho das respostas.

Se houver falha após o upload, preserve o objeto e o backup. Reinventarie
antes de retomar, confira o objeto de chave determinística e prepare outro
arquivo protegido para os registros ainda elegíveis. Use `--after` com o cursor
do lote quando a coleção exigir paginação. Perfis, arquivados e registros
mistos requerem revisão individual. O script antigo de Firebase Storage
permanece apenas para referência histórica.

### Reversão da migração

1. Suspenda o próximo lote e confirme a integridade de ambas as cópias do
   backup com a chave de recuperação.
2. Para cada anúncio afetado, compare o titular, as URLs atuais, o marcador
   de migração, os hashes originais e a mídia registrada. Separe divergências
   para revisão humana antes de qualquer gravação.
3. Com uma transação que releia o anúncio e as mídias, restaure somente os
   campos de foto do backup. Remova os campos de URL que não existiam no
   original e o marcador `fotosMigradasCloudinary`. Mantenha as demais edições.
   Preserve o objeto e os registros de mídia para auditoria e reconciliação.
4. Valide a leitura legada, a ausência de mudanças nos demais campos e a
   preservação dos objetos. Registre anúncio, revisão e operador no controle
   interno, sem publicar dados pessoais ou o conteúdo das imagens.

Diagnóstico temporário: ADOTA_DIAGNOSTICO_MIDIA=1, juntamente com
ADOTA_SOMENTE_LEITURA=1, registra contagens agregadas e testa upload,
conferência e limpeza de uma imagem sintética no Cloudinary. Não grava
documentos Firestore nem envia fotos de usuários. Desative a variável depois
de conferir os logs, para evitar repetir o teste em cada inicialização.

## Perfil do anunciante e mensagens privadas

O perfil público reutiliza o catálogo por anunciante. Apresenta nome já divulgado no anúncio, localização do anúncio, avaliações e animais disponíveis. Não expõe o documento privado de usuário, CPF, telefone, e-mail nem foto privada do perfil.

O chat interno usa quatro rotas autenticadas: POST /conversas, GET /conversas, GET /conversas/{id}/mensagens, POST /conversas/{id}/mensagens. A identidade vem do token Firebase; o tutor é obtido do anúncio no servidor. Somente os dois participantes podem acessar as mensagens pela API; administradores não têm exceção. O Firestore nega acesso direto às coleções de chat. O aplicativo consulta mensagens novas somente com o chat aberto e carrega o histórico em páginas de 50.

A API cifra o conteúdo textual com AES-256-GCM, nonce aleatório por mensagem e autenticação do contexto (conversa, mensagem e autor). Armazena no Firestore somente o conteúdo cifrado, nonce, versão e metadados necessários. HTTPS protege o transporte. Não é criptografia ponta a ponta: o servidor que possui a chave pode decifrar. Identificadores dos participantes e datas são metadados em claro, protegidos pelas regras de acesso. Nunca registre conteúdo de mensagens nem chaves em logs.

Antes de habilitar em produção, gere uma chave aleatória de 32 bytes codificada em Base64 em estação administrativa autorizada e guarde em um cofre de segredos. Configure ADOTA_CHAT_KEY_V1 pelo painel seguro do Render, sem colar a chave em chats, commits ou tickets. Faça uma cópia protegida independente da chave, separada dos backups do Firestore; perder a chave torna as mensagens irrecuperáveis. Não troque esta chave sem implementar e validar migração/rotação compatível com os dados já gravados. O chat falha fechado quando a chave está ausente ou inválida.

Retenção proposta: 365 dias contados da última atividade da conversa, com data revisarApos renovada em cada envio. Não há expiração automática nem exclusão por idade nesta entrega; após o prazo, revisar a política com os responsáveis antes de ativar limpeza. Não se trata de garantia de backup. A exclusão de conta apaga as conversas correspondentes e mensagens, inclusive para o outro participante, ressalvada eventual obrigação legal de preservação a ser definida pelos responsáveis. A política de privacidade deve esclarecer o tratamento, o período e a exclusão antes da liberação.

Publicar regras e índices do Firestore (índice composto de conversas e desativação de índices do conteúdo cifrado), configurar a chave, atualizar a API e validar as operações de escrita antes do APK de produção. Testar com duas contas controladas, verificar rejeição de terceiros e administradores, ausência de texto em claro, preservação do histórico e exclusão de conta. Não habilitar cobrança, TTL pago ou serviços adicionais. O chat não envia push de mensagens nesta versão; a caixa de conversas e atualização em primeiro plano permitem retomar o contato.

## Visibilidade de animais adotados

GET /animais retorna somente registros com adotado=false, inclusive filtros por espécie e anunciante. GET /animais/{id} não retorna animais adotados. GET /meus-animais exige token Firebase e usa o UID verificado para listar todos os anúncios do próprio tutor, incluindo adotados. O dashboard e a moderação administrativa preservam a contagem, registros e datas de adoção. As regras do Firestore negam leitura de adotados a terceiros, e as consultas diretas públicas exigem adotado=false. A reabertura muda o estado sem excluir documentos, fotos ou histórico. Antes da publicação, conferir em leitura que todos os animais disponíveis têm o campo booleano adotado=false; registros legados sem esse campo não aparecem nas consultas públicas até regularização autorizada. Publicar os índices compostos e coordenar a atualização da API, regras e APK: versões antigas que consultam /animais para Meus Anúncios não receberão mais adotados. Catálogos já exibidos em outros dispositivos são atualizados na próxima consulta; não há sincronização instantânea entre todos os clientes. URLs públicas de fotografias já conhecidas continuam públicas no Cloudinary.
