# Testes de qualidade do Adota Fácil

Os testes novos ficam em `api_python/tests/`. Eles não alteram o produto nem usam contas, fotos, Firebase ou Cloudinary de produção. A suíte existente de testes de emulador continua sendo a referência para integração com persistência, autenticação, imagens e regras reais, com dados sintéticos.

## Preparação
Na raiz do repositório, com Python 3.12 instalado:

```sh
python -m pip install -r api_python/requirements-dev.txt
cd api_python
```

| Tipo | Arquivo novo | Comando (dentro de api_python) |
|---|---|---|
| Funcionalidade | tests/test_funcionalidade.py | python -m pytest -v tests/test_funcionalidade.py |
| Estrutural | tests/test_estrutural.py | python -m pytest -v tests/test_estrutural.py |
| Carga | tests/test_carga.py | python -m pytest -v -s tests/test_carga.py |
| Regressão completa da API | tests/ | python -m pytest -q |

### Funcionalidade
Valida o contrato da API, catálogo, paginação, detalhe, cadastro, edição, adoção, arquivamento, chat, sessões inválidas, contas bloqueadas e permissões administrativas. As dependências são simuladas: as operações de escrita não persistem em banco real. Para testar a persistência, há `tests/test_emulador.py` e o workflow existente `validacao-refatoracao.yml`.

### Estrutural (caixa branca)
Verifica unicidade de rotas e operações OpenAPI, dependências de autenticação e administração, schemas de mutação, bloqueio de todas as escritas em modo somente leitura e grafo estático de imports das camadas Python. Não equivale a uma auditoria integral do código ou cobertura de todos os caminhos.

### Carga
Duas fases limitadas: 100 requisições com até 5 simultâneas e 300 com até 20 simultâneas, alternando quatro GETs públicos/autenticados. A execução é ASGI dentro do processo, sem rede externa. Mede p50, p95, p99, máximo, throughput e taxa de erros. Critério inicial de regressão local: 0% de falhas, p95 <= 2.000 ms; não é SLA nem estimativa de capacidade da hospedagem. A saída JSON aparece no terminal.

Para usar Firebase Auth e Firestore Emulator locais, instale as dependências de `functions`, inicie os emuladores do projeto **demo-adota-facil** com `firebase emulators:exec` e defina `ADOTA_CARGA_EMULADOR=1`. A carga opcional usa 80 consultas (8 simultâneas), sem gravações na API; semeia e remove apenas 12 documentos sintéticos do emulador. Recusa projeto de produção ou hosts que não sejam loopback. Exemplo a partir da raiz (Bash):

```sh
cd functions
npm install --ignore-scripts
cd ..
ADOTA_CARGA_EMULADOR=1 ADOTA_FIREBASE_PROJECT=demo-adota-facil PYTHONPATH=api_python \
  functions/node_modules/.bin/firebase emulators:exec --project demo-adota-facil --config firebase.json --only auth,firestore \
  "python -m pytest -v -s api_python/tests/test_carga.py"
```

No PowerShell, defina as variáveis com `$env:ADOTA_CARGA_EMULADOR='1'`, `$env:ADOTA_FIREBASE_PROJECT='demo-adota-facil'` e `$env:PYTHONPATH='api_python'`, depois execute o comando dos emuladores em uma linha.

Nunca aponte um teste de carga para a API Render publicada. O limite de usuários simultâneos real exige ambiente dedicado, banco separado e autorização.

### CI
O workflow `.github/workflows/testes-qualidade.yml` tem jobs separados para os três tipos de teste. Funcionalidade reaproveita a suíte Python e os testes unitários do portal e do painel; estrutura valida as rotas e dependências; carga gera o artefato `relatorio-carga-adota`. O job mobile reaproveita os testes Flutter e a análise estática. Na execução manual (Run workflow), marque emulador para também executar os testes de integração e carga contra Firebase Emulator local no runner. As regras Firebase continuam no workflow anterior.

## Ampliação dos testes

Os arquivos complementares são executados dentro de `api_python`, no mesmo ambiente virtual e **sem serviços de produção**:

- Funcionalidade: `python -m pytest -v --ignore=tests/test_carga.py --ignore=tests/test_carga_ampliada.py --ignore=tests/test_estrutural.py --ignore=tests/test_estrutural_ampliado.py --ignore=tests/test_documentacao.py`
- Estrutural: `python -m pytest -v tests/test_estrutural.py tests/test_documentacao.py tests/test_estrutural_ampliado.py`
- Carga: `python -m pytest -v -s tests/test_carga.py tests/test_carga_ampliada.py`

Os testes ampliados verificam todas as rotas privadas sem token, as rotas administrativas com usuário comum, limites de filtros do catálogo e sessão inválida. A validação estrutural compara cada operação documentada com as dependências de segurança da implementação e os contratos de erro. A carga mista alterna sete cenários com resposta HTTP 200 e três rejeições esperadas (400, 401, 403), em sete perfis de carga (incluindo as duas fases originais), totalizando 5.150 requisições e até 100 simultâneas. Cada lote exige zero respostas inesperadas e P95 de até 2.000 ms. A repetição em três lotes curtos não é um teste de resistência prolongado nem comprova capacidade da hospedagem. O teste opcional de carga no Firebase Emulator permanece separado.

Os testes de integração exigem o Firebase Emulator local e não devem usar serviços reais.
