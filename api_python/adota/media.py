import hashlib
import io
import os
from pathlib import Path
from uuid import uuid4

from firebase_admin import firestore
from google.cloud.firestore_v1 import FieldFilter
from PIL import Image, ImageOps, UnidentifiedImageError

from .repositorios import TIPOS_ANUNCIANTE, validar_id
from .schemas import ErroAdota

LIMITE_FOTO = 5 * 1024 * 1024



def verificar_cloudinary():
    if not os.environ.get("CLOUDINARY_URL"):
        return "nao_configurado"
    try:
        from cloudinary import api
        resposta = api.ping(timeout=10)
        return "ok" if resposta.get("status") == "ok" else "falha"
    except Exception:
        return "falha"


def normalizar_foto(dados):
    if not dados or len(dados) > LIMITE_FOTO:
        raise ErroAdota(413, "A foto deve ter até 5 MB.")
    try:
        with Image.open(io.BytesIO(dados), formats=["JPEG", "PNG", "WEBP"]) as original:
            if original.width * original.height > 20_000_000:
                raise ErroAdota(413, "A resolução da foto é muito grande.")
            original.thumbnail((1600, 1600))
            imagem = ImageOps.exif_transpose(original).convert("RGB")
            destino = io.BytesIO()
            imagem.save(destino, format="JPEG", quality=85, optimize=True)
            return destino.getvalue()
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError, ValueError):
        raise ErroAdota(415, "Envie uma imagem JPEG, PNG ou WebP válida.") from None


class Fotos:
    def __init__(self, repo, demo):
        self.repo = repo
        self.demo = demo
        self.pasta = Path(os.environ.get("ADOTA_MEDIA_DEMO", "media-demo"))

    def enviar(self, uid, animal, dados, origem):
        if animal is not None:
            validar_id(animal)
            if self.repo.perfil(uid).get("tipo") not in TIPOS_ANUNCIANTE:
                raise ErroAdota(403, "Perfil anunciante necessário.")
            existente = self.repo.db.collection("animais").document(animal).get()
            if existente.exists and existente.to_dict().get("anuncianteId") != uid:
                raise ErroAdota(403, "Ação restrita ao anunciante.")
        imagem = normalizar_foto(dados)
        if not self.demo and not os.environ.get("CLOUDINARY_URL"):
            raise ErroAdota(503, "Armazenamento de fotos não configurado.")
        id_foto = uuid4().hex
        chave = f"adota/{hashlib.sha256(uid.encode()).hexdigest()}/{id_foto}"
        ref = self.repo.db.collection("midiasApi").document(id_foto)
        perfil = self.repo.db.collection("usuarios").document(uid)

        @firestore.transactional
        def reservar(t):
            dados_perfil = perfil.get(transaction=t).to_dict() or {}
            if dados_perfil.get("exclusaoPendente") is True or dados_perfil.get("bloqueado") is True:
                raise ErroAdota(403, "Conta indisponível.")
            t.create(ref, {"uid": uid, "animal": animal, "chave": chave, "estado": "enviando",
                           "criadoEm": firestore.SERVER_TIMESTAMP})

        reservar(self.repo.db.transaction())
        try:
            if self.demo:
                self.pasta.mkdir(parents=True, exist_ok=True)
                (self.pasta / f"{id_foto}.jpg").write_bytes(imagem)
                url = f"{origem}/midias/{id_foto}"
            else:
                from cloudinary import uploader
                url = uploader.upload(io.BytesIO(imagem), public_id=chave, overwrite=False,
                                      resource_type="image", timeout=15)["secure_url"]
            ref.update({"url": url, "estado": "pronto"})
        except Exception:
            try:
                self.apagar_arquivo(id_foto, chave)
                ref.delete()
            except Exception:
                ref.update({"estado": "falha"})
            raise
        return {"id": id_foto, "url": url}

    def apagar_arquivo(self, id_foto, chave):
        if self.demo:
            (self.pasta / f"{id_foto}.jpg").unlink(missing_ok=True)
            return
        from cloudinary import uploader
        if not os.environ.get("CLOUDINARY_URL"):
            raise ErroAdota(503, "Armazenamento de fotos não configurado.")
        resultado = uploader.destroy(chave, resource_type="image", invalidate=True, timeout=15)
        if resultado.get("result") not in {"ok", "not found"}:
            raise ErroAdota(502, "Não foi possível remover a foto.")

    def descartar(self, uid, id_foto):
        ref = self.repo.db.collection("midiasApi").document(id_foto)
        db = self.repo.db

        @firestore.transactional
        def marcar(t):
            dados = ref.get(transaction=t).to_dict()
            if dados is None:
                return None
            if dados["uid"] != uid:
                raise ErroAdota(403, "Ação restrita ao titular da foto.")
            if dados["estado"] not in {"pronto", "falha", "excluindo"}:
                raise ErroAdota(409, "A foto ainda está em processamento.")
            animal = dados.get("animal")
            if animal:
                registros = [db.collection(c).document(animal).get(transaction=t).to_dict() or {}
                             for c in ("animais", "animaisArquivados")]
            else:
                registros = [db.collection("usuarios").document(uid).get(transaction=t).to_dict() or {}]
            url = dados.get("url")
            if url and any(url == doc.get("fotoUrl") or url in (doc.get("fotos") or []) for doc in registros):
                raise ErroAdota(409, "A foto ainda está em uso.")
            t.update(ref, {"estado": "excluindo"})
            return dados["chave"]

        chave = marcar(db.transaction())
        if chave:
            self.apagar_arquivo(id_foto, chave)
            ref.delete()

    def limpar_conta(self, uid):
        for doc in self.repo.db.collection("midiasApi").where(filter=FieldFilter("uid", "==", uid)).stream():
            dados = doc.to_dict()
            if dados.get("estado") == "enviando":
                raise ErroAdota(409, "Aguarde o término do envio de fotos e tente novamente.")
            self.apagar_arquivo(doc.id, dados["chave"])
            doc.reference.delete()
