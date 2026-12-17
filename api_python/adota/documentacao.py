"""Metadados OpenAPI, sem alterar a execução das rotas ou suas permissões."""
from copy import deepcopy

from fastapi.openapi.utils import get_openapi

TAGS = [
    {"name": "Sistema", "description": "Disponibilidade do serviço."},
    {"name": "Animais", "description": "Catálogo público e gerenciamento dos anúncios pelo tutor."},
    {"name": "Meus anúncios", "description": "Anúncios do titular autenticado, inclusive adotados."},
    {"name": "Chat", "description": "Conversas privadas entre tutor e interessado. A API cifra mensagens no armazenamento; não é criptografia ponta a ponta."},
    {"name": "Dashboard", "description": "Indicadores exclusivos de administradores."},
    {"name": "Administração", "description": "Registros e moderação. Exige claim Firebase admin=true; não concede acesso às conversas."},
    {"name": "Fotografias", "description": "Envio e descarte de fotos pelo titular."},
    {"name": "Contas", "description": "Operações da própria conta."},
]

# (método, caminho): módulo, resumo, descrição, exemplo de resposta.
OK = {"status": "ok"}
PAGINA = {"itens": [], "proximo": None}
ANIMAL = {"id": "pet-exemplo", "nome": "Lua", "especie": "Gato", "adotado": False}
ROTAS = {
    ("get", "/health"): ("Sistema", "Verificar disponibilidade", "Confirma que o processo HTTP está respondendo; não é uma prova de disponibilidade de todos os serviços.", OK),
    ("get", "/animais"): ("Animais", "Listar animais disponíveis", "Público. Filtre por espécie ou anunciante, nunca ambos. Use o cursor proximo na próxima página. Adotados não são retornados.", {"itens": [ANIMAL], "proximo": None}),
    ("get", "/animais/{id_animal}"): ("Animais", "Consultar anúncio disponível", "Público. Anúncio adotado ou inexistente retorna 404.", ANIMAL),
    ("get", "/animais/{id_animal}/contato"): ("Animais", "Consultar contato autorizado", "Exige autenticação. Rota legada de contato; não é o chat interno.", {"telefone": "5587999990000"}),
    ("post", "/animais"): ("Animais", "Cadastrar animal", "Exige perfil anunciante ativo. Envie apenas fotos autorizadas para o anúncio.", {"status": "ok", "id": "pet-exemplo"}),
    ("put", "/animais/{id_animal}"): ("Animais", "Editar anúncio próprio", "Apenas titular autorizado; não altera o estado de adoção.", OK),
    ("patch", "/animais/{id_animal}/adocao"): ("Animais", "Registrar adoção ou reabertura", "Apenas titular. Preserva documento e registra transição no histórico.", OK),
    ("delete", "/animais/{id_animal}"): ("Animais", "Arquivar anúncio próprio", "Apenas titular. Arquiva o registro, retirando-o do catálogo.", OK),
    ("get", "/meus-animais"): ("Meus anúncios", "Listar meus anúncios", "Identidade extraída do token. Inclui adotados e suporta cursor.", {"itens": [{**ANIMAL, "adotado": True}], "proximo": None}),
    ("post", "/conversas"): ("Chat", "Iniciar ou recuperar conversa", "Exige conta ativa e anúncio disponível de outro tutor.", {"id": "conversa-exemplo"}),
    ("get", "/conversas"): ("Chat", "Listar minhas conversas", "Apenas conversas das quais a conta participa; sem conteúdo textual na listagem.", PAGINA),
    ("get", "/conversas/{conversa}/mensagens"): ("Chat", "Consultar mensagens", "Apenas participantes. Paginação por cursor ou consulta incremental por depois. O servidor decifra o conteúdo autorizado.", PAGINA),
    ("post", "/conversas/{conversa}/mensagens"): ("Chat", "Enviar mensagem", "Apenas participante ativo. O ID do cliente possui 32 caracteres hexadecimais e permite repetição segura da mesma solicitação.", OK),
    ("get", "/anunciantes/{uid}/avaliacoes"): ("Animais", "Consultar avaliações do anunciante", "Público. Lista paginada de notas e comentários, sem identidade dos avaliadores.", PAGINA),
    ("post", "/conversas/{conversa}/denunciar"): ("Chat", "Denunciar outro participante", "Apenas participante ativo. O servidor determina o alvo; uma denúncia por autor e conversa. Não inclui mensagens nem concede acesso ao chat ao administrador.", OK),
    ("get", "/dashboard/resumo"): ("Dashboard", "Consultar indicadores", "Exige admin=true. Filtros de datas, espécie e localização. Totais de usuários e solicitações são globais; transições não são filtradas por localização. Indicadores de animais usam a data de cadastro.", {"totalAnimais": 12, "adotados": 4, "disponiveis": 8, "taxaAdocao": 33.3}),
    ("put", "/dispositivos/push"): ("Chat", "Registrar dispositivo", "Exige conta ativa. Vincula token FCM à instalação autenticada.", OK),
    ("post", "/dispositivos/push/remover"): ("Chat", "Desvincular dispositivo", "Exige autenticação. Remove somente o vínculo da própria conta.", OK),
    ("get", "/carrosseis"): ("Animais", "Listar banners da tela inicial", "Público. Retorna as imagens cadastradas para os dois carrosséis.", {"principal": [], "secundario": []}),
    ("post", "/admin/carrosseis/{grupo}"): ("Administração", "Adicionar banner", "Exige administrador. Imagem binária de até 5 MB; máximo de oito por carrossel.", {"id": "0123456789abcdef0123456789abcdef", "url": "https://example.invalid/banner.jpg"}),
    ("delete", "/admin/carrosseis/{grupo}/{id_foto}"): ("Administração", "Retirar banner", "Exige administrador. Remove a imagem da exibição, preservando o arquivo original.", OK),
    ("get", "/admin/{grupo}") : ("Administração", "Listar registros administrativos", "Exige admin=true. Grupos: usuarios, animais, arquivados, denuncias, auditoria. Paginação por cursor. Usuários incluem tipoAnunciante e status administrativo, sem dados privados de contato. Arquivados são consultados separadamente.", PAGINA),
    ("post", "/admin/usuarios/{uid}/{acao}"): ("Administração", "Bloquear ou desbloquear usuário", "Exige administrador e justificativa. Não permite auto-bloqueio ou moderação de outro administrador.", OK),
    ("post", "/admin/animais/{id_animal}/arquivar"): ("Administração", "Arquivar anúncio por moderação", "Exige administrador e justificativa. Operação com efeito real e auditoria.", OK),
    ("post", "/admin/denuncias/{id_denuncia}/resolver"): ("Administração", "Resolver denúncia", "Exige administrador e justificativa.", OK),
    ("post", "/fotos"): ("Fotografias", "Enviar foto", "Corpo binário JPEG, PNG ou WebP; máximo de 5 MB. Informe o animal na query.", {"id": "0123456789abcdef0123456789abcdef", "url": "https://example.invalid/foto.jpg"}),
    ("delete", "/fotos/{id_foto}"): ("Fotografias", "Descartar foto não utilizada", "Apenas titular; não remove fotos em uso.", OK),
    ("post", "/contas/excluir"): ("Contas", "Excluir a própria conta", "Operação irreversível. Exige autenticação recente (até cinco minutos). Não execute em contas reais durante testes.", OK),
    ("get", "/admin/usuarios/{uid}/perfil"): ("Administração", "Consultar perfil para suporte", "Exige admin; campos editáveis de conta comum, sem senha ou claims.", {}),
    ("patch", "/admin/usuarios/{uid}/perfil"): ("Administração", "Corrigir perfil", "Exige admin e justificativa. Não altera e-mail, senha ou permissões. Registra auditoria.", OK),
    ("post", "/admin/usuarios/cadastrar"): ("Administração", "Cadastrar usuário assistido", "Exige admin, consentimento e permissão Auth de criação. O titular define a senha por recuperação de e-mail.", OK),
    ("get", "/admin/animais/{id_animal}/detalhes"): ("Administração", "Consultar anúncio para correção", "Inclui anúncios adotados.", ANIMAL),
    ("put", "/admin/animais/{id_animal}/editar"): ("Administração", "Corrigir anúncio", "Exige admin e justificativa; preserva tutor e estado da adoção.", OK),
    ("post", "/admin/animais/cadastrar"): ("Administração", "Cadastrar anúncio assistido", "Exige tutor anunciante ativo, autorização e justificativa.", OK),
    ("post", "/admin/animais/fotos"): ("Fotografias", "Enviar foto assistida", "Exige admin, tutor ativo, autorização e justificativa; valida mídia e titularidade.", OK),

}

ERROS = {
    "400": "Parâmetros ou operação inválida.",
    "401": "Autenticação necessária, inválida ou expirada.",
    "403": "Acesso negado ou conta indisponível.",
    "404": "Recurso inexistente ou indisponível.",
    "409": "Conflito de estado.",
    "413": "Arquivo ou resolução acima do limite.",
    "415": "Formato de imagem inválido.",
    "422": "Dados de entrada inválidos.",
    "429": "Limite de frequência excedido.",
    "502": "Falha no serviço de armazenamento.",
    "503": "Serviço indisponível ou modo somente leitura.",
}


def configurar_documentacao(app):
    app.title = "Adota Fácil — API REST"
    app.version = "1.1.0"
    app.description = (
        "API Python do Adota Fácil. Use o token de identidade do Firebase no botão Authorize "
        "(sem prefixo Bearer). Rotas administrativas exigem claim admin=true no servidor. "
        "O chat é restrito aos participantes. Exemplos são fictícios. "
        "Operações de escrita afetam o ambiente real: teste somente com contas autorizadas. "
        "O modo somente leitura pode bloquear gravações. A documentação não altera permissões."
    )
    app.openapi_tags = TAGS
    app.swagger_ui_parameters = {
        "persistAuthorization": False, "displayRequestDuration": True,
        "docExpansion": "none", "filter": True, "validatorUrl": None,
        "supportedSubmitMethods": ["get"],
    }

    def gerar():
        if app.openapi_schema is not None:
            return app.openapi_schema
        schema = get_openapi(title=app.title, version=app.version,
                             description=app.description, routes=app.routes, tags=TAGS)
        componentes = schema.setdefault("components", {})
        componentes.setdefault("schemas", {})["ErroAPI"] = {
            "type": "object", "required": ["erro"],
            "properties": {"erro": {"type": "string"}},
        }
        for seguro in componentes.get("securitySchemes", {}).values():
            if seguro.get("scheme") == "bearer":
                seguro["bearerFormat"] = "Firebase ID token"
                seguro["description"] = "Token de identidade da conta, verificado pelo servidor."
        for (metodo, caminho), (tag, resumo, descricao, exemplo) in ROTAS.items():
            operacao = schema["paths"][caminho][metodo]
            operacao.update(tags=[tag], summary=resumo, description=descricao)
            respostas = operacao["responses"]
            resposta = respostas["200"].setdefault("content", {}).setdefault("application/json", {})
            resposta["example"] = deepcopy(exemplo)
            resposta["schema"] = {"type": "object", "additionalProperties": True}
            codigos = {"400", "422", "503"}
            if operacao.get("security"):
                codigos.update(("401", "403"))
            if "{" in caminho or metodo != "get":
                codigos.add("404")
            if metodo != "get":
                codigos.add("409")
            if caminho in ("/fotos", "/admin/animais/fotos", "/admin/carrosseis/{grupo}"):
                codigos.update(("413", "415", "502"))
                operacao["requestBody"] = {"required": True, "content": {
                    "application/octet-stream": {"schema": {"type": "string", "format": "binary"}}
                }}
            if caminho.startswith("/conversas"):
                codigos.add("429")
            for codigo in sorted(codigos):
                respostas[codigo] = {"description": ERROS[codigo], "content": {
                    "application/json": {"schema": {"$ref": "#/components/schemas/ErroAPI"}}
                }}
        app.openapi_schema = schema
        return schema

    app.openapi = gerar
