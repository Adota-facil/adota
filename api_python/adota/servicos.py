import re
from collections import Counter, defaultdict
from datetime import datetime, timezone
from unicodedata import normalize

from firebase_admin import firestore
from google.cloud.firestore_v1 import FieldFilter

from .repositorios import TIPOS_ANUNCIANTE, validar_id
from .schemas import ErroAdota


def contato(repo, id_animal):
    pet = repo.animal(id_animal)
    if not pet.get("anuncianteId") or pet.get("adotado") is True:
        raise ErroAdota(404, "Animal indisponível.")
    perfil = repo.perfil(pet["anuncianteId"])
    if perfil.get("bloqueado") is True or perfil.get("exclusaoPendente") is True or perfil.get("tipo") not in TIPOS_ANUNCIANTE:
        raise ErroAdota(404, "Contato indisponível.")
    digitos = re.sub(r"[^0-9]", "", str(perfil.get("telefone") or ""))
    if len(digitos) in (10, 11):
        digitos = "55" + digitos
    if not re.fullmatch(r"55[1-9][0-9]{9,10}", digitos):
        raise ErroAdota(404, "Contato indisponível.")
    return {"telefone": digitos}


def definir_bloqueio(repo, firebase, administrador, alvo, bloquear, motivo):
    validar_id(alvo)
    if administrador == alvo or (firebase.conta(alvo).custom_claims or {}).get("admin") is True:
        raise ErroAdota(403, "Ação não permitida.")
    acao = "bloquear" if bloquear else "desbloquear"
    perfil, auditoria = repo.preparar_bloqueio(administrador, alvo, acao, motivo)
    try:
        if bloquear:
            perfil.update({"bloqueado": True})
        firebase.definir_bloqueio(alvo, bloquear)
        if not bloquear:
            perfil.update({"bloqueado": False})
    except Exception:
        auditoria.update({"status": "falha"})
        raise
    auditoria.update({"status": "concluida", "concluidoEm": firestore.SERVER_TIMESTAMP})


def normalizar(valor):
    return "".join(c for c in normalize("NFD", str(valor or "")) if not "\u0300" <= c <= "\u036f").lower().strip()


def categoria(especie):
    nome = normalizar(especie)
    if nome in ("cao", "caes", "cachorro"):
        return "caes"
    if nome in ("gato", "gatos"):
        return "gatos"
    return "outros"


def momento(valor):
    if isinstance(valor, str):
        try:
            valor = datetime.fromisoformat(valor)
        except ValueError:
            return None
    if not isinstance(valor, datetime):
        return None
    return valor.astimezone(timezone.utc) if valor.tzinfo else valor.replace(tzinfo=timezone.utc)


def indicadores(animais, usuarios, solicitacoes, eventos, inicio=None, fim=None, especie=None, localizacao=None):
    if inicio and fim and inicio > fim:
        raise ErroAdota(400, "Período inválido.")

    def periodo(valor):
        return (not inicio and not fim) or (valor is not None and
            (not inicio or inicio <= valor.date()) and (not fim or fim >= valor.date()))

    base = [a for a in animais if (not especie or categoria(a.get("especie")) == categoria(especie))
            and (not localizacao or normalizar(localizacao) in normalizar(a.get("localizacao")))]
    pets = [a for a in base if periodo(momento(a.get("criadoEm")))]
    adotados = [a for a in pets if a.get("adotado") is True]
    arquivos = sum(bool(a.get("arquivadoEm")) and a.get("adotado") is not True for a in pets)
    agora = datetime.now(timezone.utc)
    especies = Counter(categoria(a.get("especie")) for a in pets)
    localidades = Counter(str(a.get("localizacao") or "Não informado") for a in pets)
    mensal = defaultdict(lambda: {"cadastrados": 0, "adotados": 0})
    transicoes = defaultdict(lambda: {"adocoes": 0, "reaberturas": 0})
    tempos = []
    esperando = 0
    for pet in pets:
        cadastro = momento(pet.get("criadoEm"))
        adocao = momento(pet.get("adotadoEm"))
        if cadastro:
            mensal[cadastro.strftime("%Y-%m")]["cadastrados"] += 1
            if not pet.get("adotado") and not pet.get("arquivadoEm") and (agora - cadastro).days >= 90:
                esperando += 1
        if cadastro and adocao and adocao >= cadastro and pet.get("adotado") is True:
            tempos.append((adocao - cadastro).total_seconds() / 86400)
    for pet in base:
        adocao = momento(pet.get("adotadoEm"))
        if pet.get("adotado") is True and adocao and periodo(adocao):
            mensal[adocao.strftime("%Y-%m")]["adotados"] += 1
    for evento in eventos:
        data = momento(evento.get("ocorridoEm"))
        acao = evento.get("acao")
        if data and periodo(data) and acao in ("adocao", "reabertura") and (
            not especie or categoria(evento.get("especie")) == categoria(especie)
        ):
            transicoes[data.strftime("%Y-%m")]["adocoes" if acao == "adocao" else "reaberturas"] += 1

    def status_saude(status):
        return sum(status in [s.strip() for s in normalizar(p.get("statusSaude")).split(",")] for p in pets)

    return {
        "totalAnimais": len(pets), "adotados": len(adotados), "arquivados": arquivos,
        "disponiveis": len(pets) - len(adotados) - arquivos,
        "taxaAdocao": round(100 * len(adotados) / len(pets), 1) if pets else 0,
        **{e: especies[e] for e in ("caes", "gatos", "outros")}, "usuarios": len(usuarios),
        "anunciantes": sum(u.get("tipo") in TIPOS_ANUNCIANTE for u in usuarios),
        "ongs": sum(normalizar(u.get("tipoAnunciante")) == "ong" for u in usuarios),
        "machos": sum(normalizar(a.get("genero")) == "macho" for a in pets),
        "femeas": sum(normalizar(a.get("genero")) == "femea" for a in pets),
        "solicitacoes": len(solicitacoes),
        "solicitacoesPendentes": sum(normalizar(s.get("status")) == "pendente" for s in solicitacoes),
        "vacinados": status_saude("vacinado"), "castrados": status_saude("castrado"),
        "aguardando90Dias": esperando,
        "adocoesSemData": sum(momento(a.get("adotadoEm")) is None for a in adotados),
        "tempoMedioDias": int(sum(tempos) / len(tempos) + 0.5) if tempos else None,
        "localidades": dict(localidades),
        "mensal": [{"mes": mes, **valores} for mes, valores in sorted(mensal.items())],
        "transicoes": [{"mes": mes, **valores} for mes, valores in sorted(transicoes.items())],
    }


def excluir_conta(repo, fotos, firebase, uid):
    db = repo.db
    perfil = db.collection("usuarios").document(uid)
    perfil.set({"exclusaoPendente": True}, merge=True)
    from .chat import apagar_conversas_conta
    apagar_conversas_conta(db, uid)
    fotos.limpar_conta(uid)
    campos = {"especie", "genero", "statusSaude", "adotado", "criadoEm", "adotadoEm"}
    for colecao in ("animais", "animaisArquivados"):
        consulta = db.collection(colecao).where(filter=FieldFilter("anuncianteId", "==", uid))
        while docs := list(consulta.limit(100).stream()):
            for doc in docs:
                arquivo = db.collection("animaisArquivados").document(doc.id)

                @firestore.transactional
                def anonimizar(t):
                    atual = doc.reference.get(transaction=t).to_dict() or {}
                    if atual.get("anuncianteId") != uid:
                        return
                    t.set(arquivo, {**{k: v for k, v in atual.items() if k in campos},
                                    "arquivadoEm": atual.get("arquivadoEm") or firestore.SERVER_TIMESTAMP})
                    if colecao == "animais":
                        t.delete(doc.reference)

                anonimizar(db.transaction())
    for colecao, campo in (
        ("solicitacoesAdocao", "adotanteId"), ("solicitacoesAdocao", "anuncianteId"),
        ("avaliacoes", "avaliadorId"), ("avaliacoes", "anuncianteId"), ("denuncias", "autorId"),
    ):
        consulta = db.collection(colecao).where(filter=FieldFilter(campo, "==", uid))
        while docs := list(consulta.limit(200).stream()):
            lote = db.batch()
            for doc in docs:
                lote.delete(doc.reference)
            lote.commit()
    from .notificacoes import remover_dispositivo
    for doc in db.collection("dispositivosPush").where(filter=FieldFilter("uid", "==", uid)).stream():
        token_push = doc.to_dict().get("token")
        if token_push:
            remover_dispositivo(db, uid, token_push)
    perfil.set({"exclusaoPendente": True})
    firebase.excluir_conta(uid)
    perfil.delete()
