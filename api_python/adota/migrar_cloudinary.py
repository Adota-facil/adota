"""Migração controlada de fotografias públicas. Nenhum campo Base64 é apagado."""
import argparse
import base64
import binascii
import hashlib
import io
import json
import os
import re
from collections import Counter
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, build_opener
from uuid import uuid4

from cryptography.fernet import Fernet, InvalidToken
from firebase_admin import firestore
from PIL import Image

from .infra import Firebase
from .media import LIMITE_FOTO
from .schemas import ErroAdota


CAMPOS_ORIGINAIS = ("fotoUrl", "fotos", "fotoBase64", "fotosBase64")
LIMITE_BACKUP = 32 * 1024 * 1024


class SemRedirecionamento(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


urlopen = build_opener(SemRedirecionamento()).open


def decodificar(valor):
    if not isinstance(valor, str) or not valor:
        raise ValueError("Base64 inválido")
    texto = re.sub(r"^data:image/(jpeg|png|webp);base64,", "", valor, flags=re.I)
    try:
        dados = base64.b64decode("".join(texto.split()), validate=True)
    except (ValueError, binascii.Error):
        raise ValueError("Base64 inválido") from None
    if not 0 < len(dados) <= LIMITE_FOTO:
        raise ValueError("Tamanho inválido")
    with Image.open(io.BytesIO(dados), formats=["JPEG", "PNG", "WEBP"]) as imagem:
        if imagem.width * imagem.height > 20_000_000:
            raise ValueError("Resolução inválida")
        imagem.verify()
    return dados


class RevisaoFoto(ValueError):
    pass


def plano(dados):
    lista = dados.get("fotosBase64") or []
    if not isinstance(lista, list):
        raise RevisaoFoto("lista_invalida")
    valores = [dados["fotoBase64"]] if dados.get("fotoBase64") else []
    valores.extend(lista)
    if not valores:
        return []
    if dados.get("fotoUrl") or dados.get("fotos"):
        raise RevisaoFoto("url_e_base64")
    uid = dados.get("anuncianteId")
    if (not isinstance(uid, str) or not uid.strip() or len(uid) > 128
            or uid in {".", ".."} or "/" in uid or uid.startswith("__") and uid.endswith("__")):
        raise RevisaoFoto("proprietario_invalido")
    try:
        imagens = list(dict.fromkeys(decodificar(v) for v in valores))
    except (ValueError, OSError, Image.DecompressionBombError):
        raise RevisaoFoto("imagem_invalida") from None
    if len(imagens) > 5:
        raise RevisaoFoto("quantidade_excedida")
    return imagens


def validar_titular(projeto, uid):
    perfil = projeto.db.collection("usuarios").document(uid).get().to_dict()
    if perfil is None:
        raise RevisaoFoto("perfil_inexistente")
    if perfil.get("bloqueado") or perfil.get("exclusaoPendente"):
        raise RevisaoFoto("perfil_indisponivel")
    try:
        conta = projeto.conta(uid)
    except ErroAdota as erro:
        if erro.status == 404:
            raise RevisaoFoto("conta_inexistente") from None
        raise
    if conta.disabled:
        raise RevisaoFoto("conta_desativada")


def inventario(db, limite=100, projeto=None):
    resultado = {}
    for colecao in ("animais", "usuarios", "animaisArquivados"):
        totais = Counter()
        docs = db.collection(colecao).select(
            ["fotoUrl", "fotos", "fotoBase64", "fotosBase64", "anuncianteId"]
        ).limit(limite + 1).stream(timeout=20)
        for indice, doc in enumerate(docs):
            if indice == limite:
                totais["amostra_limitada"] = 1
                break
            dados = doc.to_dict() or {}
            totais["registros"] += 1
            if not dados.get("fotoBase64") and not dados.get("fotosBase64"):
                totais["sem_base64"] += 1
            elif colecao != "animais":
                totais["base64_revisao_privacidade"] += 1
            else:
                try:
                    imagens = plano(dados)
                    if projeto is not None:
                        validar_titular(projeto, dados["anuncianteId"])
                    totais["elegiveis"] += 1
                    totais["fotos"] += len(imagens)
                    totais["bytes"] += sum(map(len, imagens))
                except RevisaoFoto as erro:
                    totais["revisao"] += 1
                    totais[f"revisao_{erro}"] += 1
        resultado[colecao] = dict(totais)
    return resultado


def conferir_url(url, original):
    partes = urlsplit(url)
    if (partes.scheme != "https" or partes.netloc != "res.cloudinary.com"
            or not re.match(r"^/[^/]+/image/upload/", partes.path)):
        raise ValueError("Origem de mídia inesperada")
    with urlopen(url, timeout=20) as resposta:
        if resposta.geturl() != url or resposta.read(LIMITE_FOTO + 1) != original:
            raise ValueError("Integridade da cópia não confirmada")


def testar_midia_sintetica():
    from cloudinary import uploader
    buffer = io.BytesIO()
    Image.new("RGB", (16, 16), (80, 140, 200)).save(buffer, format="PNG")
    original = buffer.getvalue()
    chave = f"adota-diagnostico/{uuid4().hex}"
    envio = conferencia = exclusao = False
    try:
        resultado = uploader.upload(io.BytesIO(original), public_id=chave,
                                    overwrite=False, resource_type="image", timeout=15)
        envio = True
        conferir_url(resultado["secure_url"], original)
        conferencia = True
    except Exception:
        pass
    finally:
        try:
            resultado = uploader.destroy(chave, resource_type="image", invalidate=True, timeout=15)
            exclusao = resultado.get("result") in {"ok", "not found"}
        except Exception:
            pass
    return {"upload": envio, "integridade": conferencia, "limpeza": exclusao}


def copiar(doc, db, imagens):
    from cloudinary import uploader
    dados = doc.to_dict()
    uid = dados["anuncianteId"]
    midias = []
    for imagem in imagens:
        digest = hashlib.sha256(imagem).hexdigest()
        identificador = hashlib.sha256(f"{doc.id}:{uid}:{digest}".encode()).hexdigest()[:32]
        chave = f"adota/{hashlib.sha256(uid.encode()).hexdigest()}/{identificador}"
        upload = uploader.upload(io.BytesIO(imagem), public_id=chave, overwrite=False,
                                 resource_type="image", timeout=20)
        url = upload["secure_url"]
        conferir_url(url, imagem)
        midias.append((identificador, chave, url, digest))

    @firestore.transactional
    def registrar(t):
        atual = doc.reference.get(transaction=t)
        if not atual.exists or atual.update_time != doc.update_time:
            raise ValueError("Documento alterado durante a cópia")
        perfil = db.collection("usuarios").document(uid).get(transaction=t).to_dict() or {}
        if not perfil or perfil.get("bloqueado") or perfil.get("exclusaoPendente"):
            raise ValueError("Perfil indisponível")
        refs = [(db.collection("midiasApi").document(i), c, u, h)
                for i, c, u, h in midias]
        existentes = [ref.get(transaction=t) for ref, _, _, _ in refs]
        for existente in existentes:
            if existente.exists:
                raise ValueError("Identificador de mídia já registrado")
        for ref, chave, url, digest in refs:
            t.create(ref, {"uid": uid, "animal": doc.id, "chave": chave,
                           "url": url, "sha256": digest, "estado": "pronto",
                           "criadoEm": firestore.SERVER_TIMESTAMP})
        urls = [u for _, _, u, _ in midias]
        t.update(doc.reference, {"fotoUrl": urls[0], "fotos": urls, "fotosMigradasCloudinary": True})

    registrar(db.transaction())


def linha_backup(doc, imagens):
    dados = doc.to_dict()
    return {
        "id": doc.id,
        "versao": str(doc.update_time),
        "uid": dados["anuncianteId"],
        "campos": {campo: dados[campo] for campo in CAMPOS_ORIGINAIS if campo in dados},
        "sha256": [hashlib.sha256(imagem).hexdigest() for imagem in imagens],
    }


def criptografia_backup():
    chave = os.environ.get("ADOTA_BACKUP_KEY", "")
    try:
        return Fernet(chave)
    except (ValueError, TypeError):
        raise ValueError("Configure uma chave Fernet no gerenciador de segredos") from None


def gravar_backup(caminho, projeto, linhas):
    original = json.dumps({"formato": 1, "projeto": projeto, "animais": linhas},
                          ensure_ascii=False).encode()
    autenticado = criptografia_backup().encrypt(original)
    if len(autenticado) > LIMITE_BACKUP:
        raise ValueError("Use um lote menor para gerar o backup")
    fd = os.open(caminho, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as arquivo:
        arquivo.write(autenticado)
        arquivo.flush()
        os.fsync(arquivo.fileno())
    if ler_backup(caminho, projeto) != linhas:
        raise ValueError("Backup gravado não confere com o lote")


def ler_backup(caminho, projeto):
    with caminho.open("rb") as arquivo:
        autenticado = arquivo.read(LIMITE_BACKUP + 1)
    if len(autenticado) > LIMITE_BACKUP:
        raise ValueError("Backup excede o limite por lote")
    try:
        backup = json.loads(criptografia_backup().decrypt(autenticado))
    except (InvalidToken, ValueError):
        raise ValueError("Backup ilegível ou chave inválida") from None
    if backup.get("formato") != 1 or backup.get("projeto") != projeto:
        raise ValueError("Backup pertence a outro projeto ou formato")
    linhas = backup["animais"]
    for linha in linhas:
        imagens = plano({**linha["campos"], "anuncianteId": linha["uid"]})
        if [hashlib.sha256(imagem).hexdigest() for imagem in imagens] != linha["sha256"]:
            raise ValueError("Backup com fotografia divergente")
    return linhas


def executar():
    parser = argparse.ArgumentParser()
    modo = parser.add_mutually_exclusive_group()
    modo.add_argument("--prepare-backup", action="store_true")
    modo.add_argument("--verify-backup", action="store_true")
    modo.add_argument("--apply", action="store_true")
    parser.add_argument("--confirm")
    parser.add_argument("--backup", type=Path)
    parser.add_argument("--limit", type=int, default=100)
    parser.add_argument("--after", help="Continuar após o último ID de documento informado")
    args = parser.parse_args()
    if not 1 <= args.limit <= 500:
        parser.error("Limite deve estar entre 1 e 500")
    if args.verify_backup:
        if not args.confirm or not args.backup:
            parser.error("Verificação exige o projeto e o arquivo de backup")
        linhas = ler_backup(args.backup, args.confirm)
        print(json.dumps({"animais_verificados": len(linhas),
                          "fotos_verificadas": sum(len(linha["sha256"]) for linha in linhas)}))
        return

    projeto = Firebase()
    if not (args.apply or args.prepare_backup):
        print(json.dumps(inventario(projeto.db, args.limit, projeto), ensure_ascii=False))
        return
    if args.confirm != projeto.projeto or not args.backup:
        parser.error("Operação exige confirmação do projeto e arquivo de backup")
    if args.apply:
        if projeto.demo or os.environ.get("ADOTA_SOMENTE_LEITURA") == "1":
            parser.error("A aplicação exige uma estação administrativa separada")
        if not os.environ.get("CLOUDINARY_URL"):
            parser.error("Configure CLOUDINARY_URL no ambiente seguro")
        protegido = ler_backup(args.backup, projeto.projeto)

    db = projeto.db
    totais = Counter()
    consulta = db.collection("animais").order_by("__name__").limit(args.limit)
    if args.after:
        consulta = consulta.start_after({"__name__": db.collection("animais").document(args.after)})
    lote = []
    ultimo = None
    for doc in consulta.stream(timeout=30):
        ultimo = doc.id
        try:
            dados = doc.to_dict() or {}
            imagens = plano(dados)
            if not imagens:
                totais["sem_base64"] += 1
                continue
            validar_titular(projeto, dados["anuncianteId"])
            lote.append((doc, imagens))
        except RevisaoFoto as erro:
            totais[f"revisao_{erro}"] += 1

    linhas = [linha_backup(doc, imagens) for doc, imagens in lote]
    if args.prepare_backup:
        gravar_backup(args.backup, projeto.projeto, linhas)
        totais["animais_protegidos"] = len(linhas)
        totais["fotos_protegidas"] = sum(len(linha["sha256"]) for linha in linhas)
    else:
        if protegido != linhas:
            parser.error("Lote mudou desde o backup. Revise o inventário e gere um novo backup.")
        for doc, imagens in lote:
            try:
                copiar(doc, db, imagens)
                totais["copiados"] += 1
                totais["fotos_verificadas"] += len(imagens)
            except Exception:
                totais["falhas_copia"] += 1
                # Numa falha ambígua, os originais e a cópia determinística são preservados.

    print(json.dumps({"totais": dict(totais), "continuar_apos": ultimo}, ensure_ascii=False))
    if totais["falhas_copia"]:
        raise SystemExit(2)


if __name__ == "__main__":
    executar()
