import secrets
from typing import Annotated, Literal
from uuid import uuid4

from firebase_admin import auth, firestore
from google.cloud.firestore_v1 import FieldFilter
from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

from .repositorios import TIPOS_ANUNCIANTE, validar_id
from .schemas import AnimalDados, ErroAdota, Identificador, Motivo

class PerfilAssistido(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    nome: str = Field(min_length=1, max_length=250)
    telefone: Annotated[str, StringConstraints(pattern=r"^[1-9]\d9\d{8}$")]
    cidade: str = Field(max_length=120)
    estado: str = Field(max_length=120)
    tipo: Literal["adotante", "anunciante", "ambos"]
    tipoAnunciante: Literal["Protetor Independente", "ONG", "Abrigo"] | None = None

    @model_validator(mode="after")
    def tipo_valido(self):
        if (self.tipo == "adotante") != (self.tipoAnunciante is None):
            raise ValueError("Tipo de anunciante incompatível.")
        return self

class EditarPerfil(Motivo):
    perfil: PerfilAssistido

class CriarPerfil(EditarPerfil):
    email: Annotated[str, StringConstraints(min_length=5, max_length=254, pattern=r"^[^\s@]+@[^\s@]+\.[^\s@]+$")]
    autorizado: Literal[True]

class EditarPet(Motivo):
    animal: AnimalDados

class CriarPet(EditarPet):
    id: Identificador
    tutor: Identificador
    autorizado: Literal[True]


def conta_comum(projeto, uid):
    conta = projeto.conta(validar_id(uid))
    if (conta.custom_claims or {}).get("admin") is True:
        raise ErroAdota(403, "Use Minha conta para editar um perfil administrativo.")
    return conta


def perfil_ativo(perfil):
    if not perfil or perfil.get("bloqueado") is True or perfil.get("exclusaoPendente") is True:
        raise ErroAdota(403, "Perfil indisponível.")


def registrar(t, db, operador, alvo, acao, motivo, campos=()):
    t.create(db.collection("auditoriaAdmin").document(), {
        "adminId": operador, "alvoId": alvo, "acao": acao, "motivo": motivo,
        "camposAlterados": list(campos), "status": "concluido",
        "criadoEm": firestore.SERVER_TIMESTAMP,
    })


def consultar_perfil(repo, projeto, uid):
    conta_comum(projeto, uid)
    perfil = repo.perfil(uid)
    if not perfil:
        raise ErroAdota(404, "Perfil não encontrado.")
    return {k: perfil.get(k) for k in PerfilAssistido.model_fields}


def editar_perfil(repo, projeto, operador, uid, dados):
    conta_comum(projeto, uid)
    db = repo.db
    ref = db.collection("usuarios").document(validar_id(uid))
    valores = dados.perfil.model_dump()

    @firestore.transactional
    def executar(t):
        atual = ref.get(transaction=t).to_dict()
        if not atual:
            raise ErroAdota(404, "Perfil não encontrado.")
        if atual.get("exclusaoPendente") is True:
            raise ErroAdota(403, "Perfil indisponível.")
        campos = [k for k, v in valores.items() if atual.get(k) != v]
        animais = []
        if "nome" in campos or (valores["tipo"] == "adotante" and atual.get("tipo") in TIPOS_ANUNCIANTE):
            animais = list(db.collection("animais").where(filter=FieldFilter("anuncianteId", "==", uid)).limit(201).stream(transaction=t))
            if len(animais) > 200:
                raise ErroAdota(409, "Mais de 200 anúncios. Solicite revisão técnica para corrigir o nome.")
        if valores["tipo"] == "adotante" and atual.get("tipo") in TIPOS_ANUNCIANTE and any(p.to_dict().get("adotado") is not True for p in animais):
            raise ErroAdota(409, "O usuário ainda possui anúncios disponíveis. Preserve o perfil anunciante.")
        if campos:
            t.update(ref, {k: valores[k] for k in campos})
            if "nome" in campos:
                for pet in animais:
                    t.update(pet.reference, {"usuarioNome": valores["nome"]})
            registrar(t, db, operador, uid, "editar_perfil", dados.motivo, campos)
    executar(db.transaction())


def criar_perfil(repo, projeto, operador, dados):
    # Senha aleatória não é retornada nem registrada; o titular usa a recuperação por e-mail.
    uid = uuid4().hex
    db = repo.db
    auditoria = db.collection("auditoriaAdmin").document()
    auditoria.create({"adminId": operador, "alvoId": uid, "acao": "cadastrar_usuario",
                      "motivo": dados.motivo, "status": "pendente", "criadoEm": firestore.SERVER_TIMESTAMP})
    try:
        auth.create_user(uid=uid, email=dados.email, password=secrets.token_urlsafe(48), app=projeto.app)
    except auth.EmailAlreadyExistsError:
        auditoria.update({"status": "email_existente"})
        raise ErroAdota(409, "Já existe uma conta com este e-mail.") from None
    except Exception:
        auditoria.update({"status": "verificar_auth"})
        raise ErroAdota(503, "Não foi possível criar a conta. Confira as permissões de cadastro antes de repetir.") from None

    @firestore.transactional
    def executar(t):
        ref = db.collection("usuarios").document(uid)
        t.create(ref, {**dados.perfil.model_dump(), "email": dados.email, "fotoUrl": "",
                       "fotoBase64": "", "favoritos": [], "criadoEm": firestore.SERVER_TIMESTAMP})
        t.update(auditoria, {"status": "concluido"})
    try:
        executar(db.transaction())
    except Exception:
        auditoria.update({"status": "verificar_perfil"})
        raise ErroAdota(503, "Conta criada no Auth, mas perfil pendente. Consulte a auditoria antes de repetir.") from None
    return {"id": uid, "status": "ok"}


def tutor_ativo(repo, projeto, tutor):
    conta = projeto.conta(validar_id(tutor))
    perfil = repo.perfil(tutor)
    perfil_ativo(perfil)
    if conta.disabled or perfil.get("tipo") not in TIPOS_ANUNCIANTE:
        raise ErroAdota(403, "Selecione um tutor ativo com perfil anunciante.")
    return perfil


def consultar_pet(repo, id_animal):
    doc = repo.db.collection("animais").document(validar_id(id_animal)).get()
    if not doc.exists:
        raise ErroAdota(404, "Animal não encontrado.")
    dados = doc.to_dict()
    return {"id": doc.id, "anuncianteId": dados.get("anuncianteId"),
            **{k: dados.get(k) for k in AnimalDados.model_fields}}


def salvar_pet(repo, projeto, operador, id_animal, dados, tutor=None):
    db = repo.db
    ref = db.collection("animais").document(validar_id(id_animal))
    arquivo = db.collection("animaisArquivados").document(ref.id)
    criando = tutor is not None
    if criando:
        tutor_ativo(repo, projeto, tutor)
    else:
        tutor = consultar_pet(repo, id_animal).get("anuncianteId")
        if not tutor:
            raise ErroAdota(409, "Anúncio sem tutor. Solicite revisão técnica.")
        projeto.conta(validar_id(tutor))
    valores = dados.animal.model_dump(exclude_unset=not criando)

    @firestore.transactional
    def executar(t):
        atual = ref.get(transaction=t).to_dict()
        perfil = db.collection("usuarios").document(validar_id(tutor)).get(transaction=t).to_dict()
        if criando:
            perfil_ativo(perfil)
            if perfil.get("tipo") not in TIPOS_ANUNCIANTE:
                raise ErroAdota(403, "Perfil anunciante necessário.")
            if atual is not None or arquivo.get(transaction=t).exists:
                raise ErroAdota(409, "Identificador já utilizado.")
            repo.validar_fotos(t, tutor, ref.id, valores, {})
            t.create(ref, {**valores, "anuncianteId": tutor, "usuarioNome": str(perfil.get("nome") or "")[:250],
                           "adotado": False, "criadoEm": firestore.SERVER_TIMESTAMP, "notificacaoViaApi": True})
            registrar(t, db, operador, ref.id, "cadastrar_animal", dados.motivo, valores)
        else:
            if atual is None or atual.get("anuncianteId") != tutor:
                raise ErroAdota(409, "Anúncio alterado. Atualize a página.")
            if perfil and perfil.get("exclusaoPendente") is True:
                raise ErroAdota(403, "Perfil indisponível.")
            extras = {}
            if "fotoUrl" in valores or "fotos" in valores:
                novas = {"fotoUrl": atual.get("fotoUrl", ""), "fotos": atual.get("fotos") or [], **valores}
                repo.validar_fotos(t, tutor, ref.id, novas, atual)
                extras = {"fotoBase64": "", "fotosBase64": []}
            campos = [k for k, v in valores.items() if atual.get(k) != v]
            if campos:
                t.update(ref, {**{k: valores[k] for k in campos}, **extras, "atualizadoEm": firestore.SERVER_TIMESTAMP})
                registrar(t, db, operador, ref.id, "editar_animal", dados.motivo, campos)
    executar(db.transaction())
    return {"id": ref.id, "status": "ok"}
