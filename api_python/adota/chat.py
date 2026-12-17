import base64
import binascii
import hashlib
import json
import os
from datetime import datetime, timedelta, timezone

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from firebase_admin import firestore
from google.cloud.firestore_v1 import FieldFilter

from .repositorios import validar_id
from .schemas import ErroAdota

COLECAO = "conversasAdocao"
MENSAGENS = "mensagensAdocao"
RETENCAO_DIAS = 365


def _chave():
    try:
        chave = base64.b64decode(os.environ.get("ADOTA_CHAT_KEY_V1", ""), validate=True)
        if len(chave) != 32:
            raise ValueError()
        return AESGCM(chave)
    except (ValueError, binascii.Error):
        raise ErroAdota(503, "Mensagens temporariamente indisponíveis.") from None


def _aad(conversa, mensagem, autor):
    return json.dumps([1, conversa, mensagem, autor], separators=(",", ":")).encode()


def cifrar(texto, conversa, mensagem, autor):
    nonce = os.urandom(12)
    cifra = _chave().encrypt(nonce, texto.encode("utf-8"), _aad(conversa, mensagem, autor))
    return {"versao": 1, "nonce": base64.b64encode(nonce).decode(),
            "cifra": base64.b64encode(cifra).decode()}


def decifrar(dados, conversa, mensagem):
    try:
        if dados.get("versao") != 1:
            raise ValueError()
        nonce = base64.b64decode(dados["nonce"], validate=True)
        cifra = base64.b64decode(dados["cifra"], validate=True)
        return _chave().decrypt(nonce, cifra, _aad(conversa, mensagem, dados["autorId"])).decode("utf-8")
    except (InvalidTag, ValueError, KeyError, TypeError):
        raise ErroAdota(503, "Não foi possível recuperar as mensagens.") from None


def _perfil_ativo(db, uid, transacao=None):
    dados = db.collection("usuarios").document(validar_id(uid)).get(transaction=transacao).to_dict() or {}
    if not dados or dados.get("bloqueado") is True or dados.get("exclusaoPendente") is True:
        raise ErroAdota(403, "Conta indisponível.")
    return dados


def _participante(ref, uid, transacao=None):
    dados = ref.get(transaction=transacao).to_dict()
    if not dados or uid not in dados.get("participantes", []):
        raise ErroAdota(404, "Conversa indisponível.")
    return dados


def revisar_apos():
    return datetime.now(timezone.utc) + timedelta(days=RETENCAO_DIAS)


def _data(valor):
    return valor.isoformat() if isinstance(valor, datetime) else None


class Chat:
    def __init__(self, db):
        self.db = db

    def abrir(self, uid, pet_id):
        _chave()
        db = self.db
        pet_ref = db.collection("animais").document(validar_id(pet_id))

        @firestore.transactional
        def executar(t):
            pet = pet_ref.get(transaction=t).to_dict()
            if not pet or pet.get("adotado") is True:
                raise ErroAdota(404, "Anúncio indisponível.")
            tutor = pet.get("anuncianteId")
            if not isinstance(tutor, str) or not tutor or tutor == uid:
                raise ErroAdota(400, "Não é possível conversar consigo mesmo.")
            _perfil_ativo(db, uid, t)
            _perfil_ativo(db, tutor, t)
            id_conversa = hashlib.sha256(json.dumps([pet_id, uid, tutor], separators=(",", ":")).encode()).hexdigest()
            ref = db.collection(COLECAO).document(id_conversa)
            atual = ref.get(transaction=t).to_dict()
            if atual is None:
                t.create(ref, {"petId": pet_id, "participantes": [uid, tutor],
                               "adotanteId": uid, "tutorId": tutor,
                               "criadoEm": firestore.SERVER_TIMESTAMP,
                               "atualizadoEm": firestore.SERVER_TIMESTAMP,
                               "revisarApos": revisar_apos()})
            elif uid not in atual.get("participantes", []) or tutor not in atual.get("participantes", []):
                raise ErroAdota(404, "Conversa indisponível.")
            return {"id": id_conversa}

        return executar(db.transaction())

    def enviar(self, uid, conversa, mensagem, texto, apos_envio=None):
        db = self.db
        ref = db.collection(COLECAO).document(validar_id(conversa))
        msg = ref.collection(MENSAGENS).document(validar_id(mensagem))
        if not texto.strip() or len(texto) > 2000:
            raise ErroAdota(422, "Informe uma mensagem de até 2000 caracteres.")
        cifrado = cifrar(texto.strip(), conversa, mensagem, uid)

        @firestore.transactional
        def executar(t):
            dados = _participante(ref, uid, t)
            for pessoa in dados["participantes"]:
                _perfil_ativo(db, pessoa, t)
            anterior = msg.get(transaction=t).to_dict()
            if anterior is not None:
                if anterior.get("autorId") != uid or decifrar(anterior, conversa, mensagem) != texto.strip():
                    raise ErroAdota(409, "Identificador de mensagem já utilizado.")
                return None
            campo = "ultimoEnvioTutor" if uid == dados["tutorId"] else "ultimoEnvioAdotante"
            anterior_envio = dados.get(campo)
            if isinstance(anterior_envio, datetime) and (datetime.now(timezone.utc) - anterior_envio).total_seconds() < 0.75:
                raise ErroAdota(429, "Aguarde um instante antes de enviar outra mensagem.")
            t.create(msg, {**cifrado, "autorId": uid, "criadoEm": firestore.SERVER_TIMESTAMP})
            t.update(ref, {"atualizadoEm": firestore.SERVER_TIMESTAMP,
                           campo: firestore.SERVER_TIMESTAMP, "revisarApos": revisar_apos()})
            return next((p for p in dados["participantes"] if p != uid), None)

        destinatario = executar(db.transaction())
        if destinatario and apos_envio:
            apos_envio(destinatario)
        return {"status": "ok"}

    def denunciar(self, uid, conversa, motivo):
        motivo = motivo.strip()
        if not 5 <= len(motivo) <= 500:
            raise ErroAdota(422, "Informe um motivo de 5 a 500 caracteres.")
        db = self.db
        ref = db.collection(COLECAO).document(validar_id(conversa))
        denuncia_id = hashlib.sha256(json.dumps(["denuncia", conversa, uid], separators=(",", ":")).encode()).hexdigest()
        denuncia = db.collection("denuncias").document(denuncia_id)

        @firestore.transactional
        def executar(t):
            _perfil_ativo(db, uid, t)
            dados = _participante(ref, uid, t)
            outro = next((p for p in dados["participantes"] if p != uid), None)
            if not outro or outro not in (dados.get("tutorId"), dados.get("adotanteId")):
                raise ErroAdota(404, "Conversa indisponível.")
            atual = denuncia.get(transaction=t).to_dict()
            if atual:
                raise ErroAdota(409, "Esta conversa já foi denunciada por você.")
            t.create(denuncia, {"tipo": "usuario", "animalId": dados["petId"],
                               "usuarioDenunciadoId": outro, "autorId": uid,
                               "perfilDenunciado": "anunciante" if outro == dados["tutorId"] else "adotante",
                               "motivo": motivo, "status": "pendente",
                               "criadoEm": firestore.SERVER_TIMESTAMP})
            return {"status": "ok"}

        return executar(db.transaction())

    def listar(self, uid, cursor=None):
        _chave()
        _perfil_ativo(self.db, uid)
        colecao = self.db.collection(COLECAO)
        consulta = colecao.where(filter=FieldFilter("participantes", "array_contains", uid)).order_by(
            "atualizadoEm", direction=firestore.Query.DESCENDING)
        if cursor:
            doc = colecao.document(validar_id(cursor)).get()
            if not doc.exists or uid not in (doc.to_dict() or {}).get("participantes", []):
                raise ErroAdota(400, "Atualize a lista de conversas.")
            consulta = consulta.start_after(doc)
        docs = list(consulta.limit(26).stream())
        itens = []
        for doc in docs[:25]:
            dados = doc.to_dict()
            outro = next((p for p in dados["participantes"] if p != uid), "")
            perfil = self.db.collection("usuarios").document(validar_id(outro)).get().to_dict() or {}
            nome = "Usuário"
            if not perfil.get("bloqueado") and not perfil.get("exclusaoPendente"):
                nome = str(perfil.get("nome") or "Usuário")[:250]
            pet = self.db.collection("animais").document(validar_id(dados["petId"])).get().to_dict() or {}
            itens.append({"id": doc.id, "petId": dados["petId"], "petNome": str(pet.get("nome") or "Anúncio indisponível")[:180],
                          "nome": nome, "atualizadoEm": _data(dados.get("atualizadoEm"))})
        itens.sort(key=lambda d: d["atualizadoEm"] or "", reverse=True)
        return {"itens": itens, "proximo": docs[24].id if len(docs) > 25 else None}

    def mensagens(self, uid, conversa, cursor=None, depois=None):
        _chave()
        _perfil_ativo(self.db, uid)
        ref = self.db.collection(COLECAO).document(validar_id(conversa))
        _participante(ref, uid)
        colecao = ref.collection(MENSAGENS)
        if cursor and depois:
            raise ErroAdota(400, "Use um cursor por vez.")
        consulta = colecao.order_by("criadoEm", direction=firestore.Query.ASCENDING if depois else firestore.Query.DESCENDING)
        if cursor or depois:
            doc = colecao.document(validar_id(cursor or depois)).get()
            if not doc.exists:
                raise ErroAdota(400, "Atualize a conversa.")
            consulta = consulta.start_after(doc)
        docs = list(consulta.limit(51).stream())
        itens = [{"id": doc.id, "texto": decifrar(doc.to_dict(), conversa, doc.id),
                  "minha": doc.get("autorId") == uid, "criadoEm": _data(doc.get("criadoEm"))}
                 for doc in docs[:50]]
        return {"itens": itens, "proximo": docs[49].id if len(docs) > 50 else None}


def apagar_conversas_conta(db, uid):
    consulta = db.collection(COLECAO).where(filter=FieldFilter("participantes", "array_contains", uid))
    while docs := list(consulta.limit(25).stream()):
        for doc in docs:
            db.recursive_delete(doc.reference)
