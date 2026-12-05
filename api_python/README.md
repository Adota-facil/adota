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

Para validar as notificações, mantenha `ADOTA_FCM=0` durante a homologação pública inicial. Após aprovar a mudança, use `ADOTA_FCM=1` para notificar os inscritos em `novos_animais` depois de cadastrar um anúncio pela API Python. Coordene a troca com o gatilho antigo `notificarNovoAnimal`, caso ele esteja implantado, para evitar notificações duplicadas. Falhas no FCM são registradas e o anúncio permanece salvo.

O Cloudinary recebe apenas novos uploads pela API. As fotos legadas continuam referenciadas no Firestore. A exclusão pela API limpa a mídia registrada no Cloudinary e anonimiza os dados vinculados. Objetos antigos do Firebase Storage dependem de inventário e procedimento de limpeza próprio. As regras do Firestore devem ser homologadas e publicadas junto à versão aprovada para bloquear escritas de clientes antigos durante a exclusão de conta. Nunca exponha chaves administrativas no app.

## Política de compilação durante a revisão

O GitHub Actions executa os testes e auditorias sem gerar APK. A produção de um novo APK fica para uma etapa explícita após o merge na main. O serviço Render de homologação deve continuar em modo somente leitura e com FCM desativado até a autorização da equipe para a transição.


## Migração Cloudinary de fotografias existentes

O comando abaixo usa as credenciais Firebase do projeto autorizado e a
variável CLOUDINARY_URL no ambiente seguro. Execute a partir de api_python.

    python -m adota.migrar_cloudinary

A simulação apenas inventaria até 100 documentos por coleção, sem gravar
no Firebase ou no Cloudinary. O resultado sinaliza se a amostra foi limitada.

Para copiar fotos públicas do catálogo, após revisar a simulação e os testes,
execute em uma estação administrativa autorizada (não em endpoint público):

    python -m adota.migrar_cloudinary --apply --confirm adota-facil-8c2b9 --backup backup-fotos-001.jsonl --limit 100

O arquivo de backup deve ser novo e mantido fora do Git em armazenamento
protegido. A rotina valida formato, guarda os campos originais antes do upload,
confere os bytes baixados da URL do Cloudinary e só então registra as novas
URLs e metadados de mídia em transação, exigindo que o documento permaneça
inalterado. Não apaga Base64. Em falhas ambíguas, mantém as cópias para revisão.
Use --after com o cursor continuar_apos para avançar para o próximo lote e
um nome de backup exclusivo. Revise registros mistos, perfis e animais
arquivados separadamente; não publique imagens privadas por padrão.

Após o merge e homologação do app, planeje uma etapa separada de remoção do
Base64 somente com backup restaurável e comparação das URLs/bytes. Não use
o script antigo de migração para Firebase Storage enquanto o bucket estiver
indisponível. A migração não é executada automaticamente na inicialização.

Diagnóstico temporário: ADOTA_DIAGNOSTICO_MIDIA=1, juntamente com
ADOTA_SOMENTE_LEITURA=1, registra contagens agregadas e testa upload,
conferência e limpeza de uma imagem sintética no Cloudinary. Não grava
documentos Firestore nem envia fotos de usuários. Desative a variável depois
de conferir os logs, para evitar repetir o teste em cada inicialização.
