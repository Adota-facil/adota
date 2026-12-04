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
