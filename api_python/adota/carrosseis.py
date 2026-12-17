import io
import os
from typing import Literal
from urllib.parse import urlparse
from uuid import uuid4

from firebase_admin import firestore

from .media import normalizar_foto
from .schemas import ErroAdota

GrupoCarrossel = Literal["principal", "secundario"]
GRUPOS = ("principal", "secundario")
LIMITE_BANNERS = 8


def _itens(doc):
    dados = doc.to_dict() or {}
    itens = dados.get("itens", [])
    return itens if isinstance(itens, list) else []


def listar_carrosseis(db):
    return {grupo: [{"id": item["id"], "url": item["url"]}
                    for item in _itens(db.collection("carrosseis").document(grupo).get())
                    if isinstance(item, dict) and "id" in item and "url" in item]
            for grupo in GRUPOS}


def adicionar_banner(db, grupo, operador, dados, demo=False):
    ref = db.collection("carrosseis").document(grupo)
    if len(_itens(ref.get())) >= LIMITE_BANNERS:
        raise ErroAdota(409, "Limite de oito imagens por carrossel.")
    imagem = normalizar_foto(dados)
    if demo or not os.environ.get("CLOUDINARY_URL"):
        raise ErroAdota(503, "Armazenamento de banners não configurado.")
    from cloudinary import uploader
    identificador = uuid4().hex
    chave = f"adota/carrosseis/{grupo}/{identificador}"
    url = uploader.upload(io.BytesIO(imagem), public_id=chave, overwrite=False,
                          resource_type="image", timeout=15)["secure_url"]
    destino = urlparse(url)
    if destino.scheme != "https" or destino.hostname != "res.cloudinary.com":
        raise ErroAdota(502, "Endereço da imagem inválido.")
    item = {"id": identificador, "url": url}

    @firestore.transactional
    def salvar(t):
        itens = _itens(ref.get(transaction=t))
        if len(itens) >= LIMITE_BANNERS:
            raise ErroAdota(409, "Limite de oito imagens por carrossel.")
        t.set(ref, {"itens": [*itens, item]})
        t.create(db.collection("auditoriaAdmin").document(), {
            "acao": "adicionar_banner", "adminId": operador, "alvoId": identificador,
            "motivo": grupo, "status": "concluido", "criadoEm": firestore.SERVER_TIMESTAMP,
        })
    try:
        salvar(db.transaction())
    except ErroAdota:
        uploader.destroy(chave, resource_type="image", invalidate=True, timeout=15)
        raise
    return item


def remover_banner(db, grupo, operador, identificador):
    ref = db.collection("carrosseis").document(grupo)

    @firestore.transactional
    def salvar(t):
        itens = _itens(ref.get(transaction=t))
        restantes = [item for item in itens if item.get("id") != identificador]
        if len(itens) == len(restantes):
            raise ErroAdota(404, "Imagem não encontrada.")
        t.set(ref, {"itens": restantes})
        t.create(db.collection("auditoriaAdmin").document(), {
            "acao": "remover_banner", "adminId": operador, "alvoId": identificador,
            "motivo": grupo, "status": "concluido", "criadoEm": firestore.SERVER_TIMESTAMP,
        })
    salvar(db.transaction())
    return {"status": "ok"}
