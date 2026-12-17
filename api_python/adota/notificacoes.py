import logging
import os

from firebase_admin import messaging

logger = logging.getLogger(__name__)


def notificar_novo_animal(projeto, id_animal):
    if os.environ.get("ADOTA_FCM") != "1" or projeto.demo:
        return
    mensagem = messaging.Message(
        topic="novos_animais",
        notification=messaging.Notification(
            title="Novo animal para adoção",
            body="Confira os novos anúncios no Adota Fácil.",
        ),
        data={"animalId": id_animal},
    )
    try:
        messaging.send(mensagem, app=projeto.app)
    except Exception as erro:
        logger.warning("Anúncio salvo, mas o envio da notificação falhou: %s", type(erro).__name__)


def _ref_dispositivo(db, token):
    import hashlib
    return db.collection("dispositivosPush").document(hashlib.sha256(token.encode()).hexdigest())


def registrar_dispositivo(db, uid, token):
    from datetime import datetime, timedelta, timezone
    # O token identifica uma instalação: um novo login substitui o vínculo anterior.
    _ref_dispositivo(db, token).set({
        "uid": uid, "token": token,
        "expiraEm": datetime.now(timezone.utc) + timedelta(days=30),
    })
    return {"status": "ok"}


def remover_dispositivo(db, uid, token):
    from firebase_admin import firestore
    ref = _ref_dispositivo(db, token)

    @firestore.transactional
    def remover(t):
        atual = ref.get(transaction=t).to_dict() or {}
        if atual.get("uid") == uid:
            t.delete(ref)
    remover(db.transaction())
    return {"status": "ok"}


def notificar_nova_mensagem(projeto, uid):
    from datetime import datetime, timezone
    from google.cloud.firestore_v1 import FieldFilter

    if os.environ.get("ADOTA_FCM_CHAT") != "1" or projeto.demo or not uid:
        return
    try:
        db = projeto.db
        perfil = db.collection("usuarios").document(uid).get().to_dict() or {}
        if not perfil or perfil.get("bloqueado") or perfil.get("exclusaoPendente"):
            return
        docs = db.collection("dispositivosPush").where(
            filter=FieldFilter("uid", "==", uid)).limit(100).stream()
        agora = datetime.now(timezone.utc)
        for doc in docs:
            dados = doc.to_dict()
            token = dados.get("token")
            expira = dados.get("expiraEm")
            if not token or not isinstance(expira, datetime) or expira <= agora:
                if token:
                    remover_dispositivo(db, uid, token)
                continue
            # Nenhum texto, nome, ID de conversa ou identidade é divulgado pelo push.
            try:
                messaging.send(messaging.Message(
                    token=token,
                    notification=messaging.Notification(
                        title="Adota Fácil", body="Você tem uma nova mensagem."),
                    data={"tipo": "chat"},
                    android=messaging.AndroidConfig(priority="high"),
                ), app=projeto.app)
            except messaging.UnregisteredError:
                remover_dispositivo(db, uid, token)
            except Exception as erro:
                logger.warning("Push de chat indisponível: %s", type(erro).__name__)
    except Exception as erro:
        logger.warning("Envio de push de chat indisponível: %s", type(erro).__name__)
