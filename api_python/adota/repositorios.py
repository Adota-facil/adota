from firebase_admin import firestore
from google.cloud.firestore_v1 import FieldFilter

from .schemas import ErroAdota

CAMPOS_PUBLICOS = (
    "nome", "especie", "statusSaude", "idade", "porte", "genero", "fotoUrl",
    "adotado", "criadoEm", "raca", "descricao", "localizacao", "anuncianteId",
    "usuarioNome", "fotos", "fotoBase64", "fotosBase64",
)
CAMPOS_ADMIN = {
    "usuarios": ("nome", "tipo", "tipoAnunciante", "cidade", "estado", "bloqueado"),
    "animais": ("nome", "especie", "adotado", "adotadoEm", "localizacao"),
    "arquivados": ("nome", "especie", "adotado", "adotadoEm", "arquivadoEm", "localizacao"),
    "denuncias": ("animalId", "tipo", "usuarioDenunciadoId", "perfilDenunciado", "motivo", "status", "criadoEm"),
    "auditoria": ("acao", "alvoId", "motivo", "adminId", "criadoEm", "status"),
}
TIPOS_ANUNCIANTE = ("anunciante", "ambos")


def validar_id(valor):
    if not isinstance(valor, str) or not valor or len(valor) > 150 or valor in (".", "..") or "/" in valor:
        raise ErroAdota(400, "Identificador inválido.")
    return valor


def dados_publicos(doc):
    dados = doc.to_dict() or {}
    resposta = {k: dados[k] for k in CAMPOS_PUBLICOS if k in dados}
    if dados.get("fotosMigradasCloudinary") is True and dados.get("fotoUrl") and dados.get("fotos"):
        resposta.pop("fotoBase64", None)
        resposta.pop("fotosBase64", None)
    return {**resposta, "id": doc.id}


class Repositorio:
    def __init__(self, db):
        self.db = db

    def perfil(self, uid):
        return self.db.collection("usuarios").document(validar_id(uid)).get().to_dict() or {}

    def listar_animais(self, categoria, cursor, anunciante, incluir_adotados=False):
        colecao = self.db.collection("animais")
        consulta = colecao
        if not incluir_adotados:
            consulta = consulta.where(filter=FieldFilter("adotado", "==", False))
        if anunciante:
            consulta = consulta.where(filter=FieldFilter("anuncianteId", "==", anunciante)).order_by("__name__")
        else:
            if categoria:
                consulta = consulta.where(filter=FieldFilter("especie", "==", categoria))
            consulta = consulta.order_by("criadoEm", direction=firestore.Query.DESCENDING)
        if cursor:
            doc = colecao.document(validar_id(cursor)).get()
            if not doc.exists or (not anunciante and doc.to_dict().get("criadoEm") is None):
                raise ErroAdota(400, "Lista alterada. Atualize a pesquisa.")
            dados = doc.to_dict()
            if (anunciante and dados.get("anuncianteId") != anunciante) or (categoria and dados.get("especie") != categoria):
                raise ErroAdota(400, "Cursor inválido.")
            consulta = consulta.start_after(doc)
        docs = list(consulta.limit(26).stream())
        return {
            "itens": [dados_publicos(doc) for doc in docs[:25]],
            "proximo": docs[24].id if len(docs) > 25 else None,
        }

    def animal(self, id_animal, incluir_adotados=False):
        doc = self.db.collection("animais").document(validar_id(id_animal)).get()
        if not doc.exists or (not incluir_adotados and doc.to_dict().get("adotado") is True):
            raise ErroAdota(404, "Animal não encontrado.")
        return dados_publicos(doc)

    def alterar_animal(self, uid, id_animal, acao, valores=None, motivo=None):
        ref = self.db.collection("animais").document(validar_id(id_animal))
        arquivo = self.db.collection("animaisArquivados").document(ref.id)
        usuario = self.db.collection("usuarios").document(uid)
        historico = self.db.collection("historicoAdocoes").document()
        auditoria = self.db.collection("auditoriaAdmin").document()

        @firestore.transactional
        def executar(t):
            perfil = usuario.get(transaction=t).to_dict() or {}
            atual = ref.get(transaction=t).to_dict()
            if perfil.get("bloqueado") is True or perfil.get("exclusaoPendente") is True:
                raise ErroAdota(403, "Conta indisponível.")
            if acao == "criar":
                if perfil.get("tipo") not in TIPOS_ANUNCIANTE:
                    raise ErroAdota(403, "Perfil anunciante necessário.")
                if atual or arquivo.get(transaction=t).exists:
                    raise ErroAdota(409, "Identificador já utilizado.")
                self.validar_fotos(t, uid, ref.id, valores, {})
                t.create(ref, {**valores, "anuncianteId": uid, "usuarioNome": str(perfil.get("nome") or "")[:250],
                               "adotado": False, "criadoEm": firestore.SERVER_TIMESTAMP,
                               "notificacaoViaApi": True})
                return
            if atual is None:
                raise ErroAdota(404, "Animal não encontrado.")
            if acao != "moderar" and atual.get("anuncianteId") != uid:
                raise ErroAdota(403, "Ação restrita ao anunciante.")
            if acao == "editar":
                mudou_foto = self.validar_fotos(t, uid, ref.id, valores, atual)
                extras = {"fotoBase64": "", "fotosBase64": []} if mudou_foto else {}
                t.update(ref, {**valores, **extras, "atualizadoEm": firestore.SERVER_TIMESTAMP})
            elif acao == "adocao":
                if (atual.get("adotado") is True) == valores["adotado"]:
                    return
                adotado = valores["adotado"]
                t.update(ref, {"adotado": adotado, "adotadoEm": firestore.SERVER_TIMESTAMP if adotado else firestore.DELETE_FIELD,
                               "atualizadoEm": firestore.SERVER_TIMESTAMP, "historicoAdocaoApiId": historico.id})
                t.create(historico, {"acao": "adocao" if adotado else "reabertura",
                                     "especie": atual.get("especie") or "Outros", "ocorridoEm": firestore.SERVER_TIMESTAMP})
            else:
                extras = {"motivoArquivamento": motivo} if motivo else {}
                t.create(arquivo, {**atual, **extras, "arquivadoEm": firestore.SERVER_TIMESTAMP})
                t.delete(ref)
                if motivo:
                    t.create(auditoria, {"acao": "arquivar", "alvoId": ref.id, "adminId": uid, "motivo": motivo,
                                         "criadoEm": firestore.SERVER_TIMESTAMP})

        executar(self.db.transaction())

    def validar_fotos(self, transacao, uid, animal, novas, anteriores):
        urls = set(filter(None, [novas.get("fotoUrl"), *novas.get("fotos", [])]))
        velhas = set(filter(lambda x: isinstance(x, str), [anteriores.get("fotoUrl"),
                    *(anteriores.get("fotos") if isinstance(anteriores.get("fotos"), list) else [])]))
        for url in urls - velhas:
            docs = list(self.db.collection("midiasApi").where(filter=FieldFilter("url", "==", url)).limit(1).stream(transaction=transacao))
            dados = docs[0].to_dict() if docs else {}
            if dados.get("uid") != uid or dados.get("animal") != animal or dados.get("estado") != "pronto":
                raise ErroAdota(400, "Foto indisponível para este anúncio.")
        return bool(urls - velhas)

    def dados_indicadores(self):
        campos_animais = ("especie", "adotado", "criadoEm", "adotadoEm", "localizacao", "statusSaude", "genero", "arquivadoEm")
        grupos = [
            ("animais", campos_animais), ("animaisArquivados", campos_animais),
            ("usuarios", ("tipo", "tipoAnunciante")), ("solicitacoesAdocao", ("status",)),
            ("historicoAdocoes", ("acao", "especie", "ocorridoEm")),
        ]
        ativos, arquivos, usuarios, solicitacoes, historico = (
            [d.to_dict() for d in self.db.collection(nome).select(campos).stream()]
            for nome, campos in grupos
        )
        return ativos + arquivos, usuarios, solicitacoes, historico

    def listar_admin(self, grupo, cursor):
        colecao = self.db.collection({"auditoria": "auditoriaAdmin", "arquivados": "animaisArquivados"}.get(grupo, grupo))
        consulta = colecao.select(CAMPOS_ADMIN[grupo]).order_by("__name__")
        if cursor:
            consulta = consulta.start_after({"__name__": colecao.document(validar_id(cursor))})
        docs = list(consulta.limit(51).stream())
        return {
            "itens": [{**d.to_dict(), "id": d.id} for d in docs[:50]],
            "proximo": docs[49].id if len(docs) > 50 else None,
        }

    def resolver_denuncia(self, uid, id_denuncia, motivo):
        ref = self.db.collection("denuncias").document(validar_id(id_denuncia))
        auditoria = self.db.collection("auditoriaAdmin").document()

        @firestore.transactional
        def executar(t):
            dados = ref.get(transaction=t).to_dict() or {}
            if dados.get("status") != "pendente":
                raise ErroAdota(409, "Denúncia indisponível para essa ação.")
            t.update(ref, {"status": "resolvida", "resolvidoEm": firestore.SERVER_TIMESTAMP})
            t.create(auditoria, {"acao": "resolver", "alvoId": ref.id, "adminId": uid, "motivo": motivo,
                                 "criadoEm": firestore.SERVER_TIMESTAMP})

        executar(self.db.transaction())

    def preparar_bloqueio(self, uid, alvo, acao, motivo):
        ref = self.db.collection("usuarios").document(validar_id(alvo))
        auditoria = self.db.collection("auditoriaAdmin").document()
        if not ref.get().exists:
            raise ErroAdota(404, "Perfil inexistente.")
        auditoria.create({"acao": acao, "alvoId": alvo, "adminId": uid, "motivo": motivo,
                          "status": "pendente", "criadoEm": firestore.SERVER_TIMESTAMP})
        return ref, auditoria
