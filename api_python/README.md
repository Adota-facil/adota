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
