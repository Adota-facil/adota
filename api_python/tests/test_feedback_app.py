from datetime import datetime, timedelta, timezone
from unittest.mock import Mock

from fastapi.testclient import TestClient

from adota.main import app, firebase, repositorio
from adota.notificacoes import notificar_nova_mensagem, registrar_dispositivo


def test_carrosseis_e_dispositivos_autorizacao(monkeypatch):
    repo = Mock()
    projeto = Mock(demo=True)
    repo.perfil.return_value = {"tipo": "adotante"}
    repo.db.collection.return_value.document.return_value.get.return_value.to_dict.return_value = {"itens": []}
    projeto.verificar.return_value = {"uid": "usuario"}
    monkeypatch.setitem(app.dependency_overrides, repositorio, lambda: repo)
    monkeypatch.setitem(app.dependency_overrides, firebase, lambda: projeto)
    monkeypatch.delenv("ADOTA_SOMENTE_LEITURA", raising=False)
    token = "a" * 100
    headers = {"Authorization": "Bearer teste"}
    with TestClient(app) as cliente:
        assert cliente.get("/carrosseis").json() == {"principal": [], "secundario": []}
        assert cliente.post("/admin/carrosseis/principal", content=b"foto").status_code == 401
        assert cliente.post("/admin/carrosseis/principal", headers=headers, content=b"foto").status_code == 403
        assert cliente.delete("/admin/carrosseis/principal/" + "a" * 32, headers=headers).status_code == 403
        assert cliente.put("/dispositivos/push", json={"token": token}).status_code == 401
        assert cliente.put("/dispositivos/push", headers=headers, json={"token": token, "uid": "outro"}).status_code == 422
        assert cliente.put("/dispositivos/push", headers=headers, json={"token": token}).status_code == 200
        projeto.verificar.return_value = {"uid": "admin", "admin": True}
        assert cliente.post("/admin/carrosseis/invalido", headers=headers, content=b"foto").status_code == 422
        assert cliente.post("/admin/carrosseis/principal", headers=headers, content=b"x" * (5 * 1024 * 1024 + 1)).status_code == 413


def test_token_vinculado_e_push_sem_conteudo(monkeypatch):
    projeto = Mock(demo=False)
    db = projeto.db
    token = "a" * 100
    registrar_dispositivo(db, "destinatario", token)
    dados = db.collection.return_value.document.return_value.set.call_args.args[0]
    assert dados["uid"] == "destinatario"
    assert dados["token"] == token
    assert dados["expiraEm"] > datetime.now(timezone.utc)
    perfil = db.collection.return_value.document.return_value.get.return_value
    perfil.to_dict.return_value = {"tipo": "adotante"}
    doc = Mock()
    doc.to_dict.return_value = {"uid": "destinatario", "token": token,
                                "expiraEm": datetime.now(timezone.utc) + timedelta(days=1)}
    db.collection.return_value.where.return_value.limit.return_value.stream.return_value = [doc]
    envio = Mock()
    monkeypatch.setattr("adota.notificacoes.messaging.send", envio)
    monkeypatch.setenv("ADOTA_FCM_CHAT", "1")
    notificar_nova_mensagem(projeto, "destinatario")
    mensagem = envio.call_args.args[0]
    assert mensagem.token == token
    assert mensagem.data == {"tipo": "chat"}
    assert mensagem.notification.body == "Você tem uma nova mensagem."
    envio.reset_mock()
    monkeypatch.setenv("ADOTA_FCM_CHAT", "0")
    notificar_nova_mensagem(projeto, "destinatario")
    envio.assert_not_called()
