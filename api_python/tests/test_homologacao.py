from types import SimpleNamespace
from unittest.mock import Mock

from fastapi.testclient import TestClient

from adota.main import app, firebase, repositorio
from adota.notificacoes import notificar_novo_animal


def test_homologacao_bloqueia_escrita_antes_de_chamar_firebase(monkeypatch):
    monkeypatch.setenv("ADOTA_SOMENTE_LEITURA", "1")
    autorizar = Mock(side_effect=AssertionError("Não deve consultar o Firebase"))
    monkeypatch.setitem(app.dependency_overrides, firebase, autorizar)
    with TestClient(app) as cliente:
        assert cliente.get("/health").status_code == 200
        assert cliente.post("/animais", json={"id": "pet-1"}).status_code == 503
        assert cliente.delete("/animais/pet-1").status_code == 503
        assert cliente.post("/contas/excluir").status_code == 503
    autorizar.assert_not_called()


def test_aviso_e_enviado_apos_salvar_e_falha_fcm_nao_desfaz_anuncio(monkeypatch):
    monkeypatch.setenv("ADOTA_FCM", "1")
    chamadas = []
    repo = Mock()
    repo.perfil.return_value = {"tipo": "anunciante"}
    repo.alterar_animal.side_effect = lambda *args: chamadas.append("salvou")
    projeto = Mock(demo=False)
    projeto.verificar.return_value = {"uid": "tutor"}

    def falhar_fcm(mensagem, *, app):
        assert mensagem.topic == "novos_animais"
        assert mensagem.data == {"animalId": "pet-1"}
        assert app is projeto.app
        chamadas.append("notificou")
        raise RuntimeError("Falha FCM simulada")

    monkeypatch.setattr("adota.notificacoes.messaging.send", falhar_fcm)
    monkeypatch.setitem(app.dependency_overrides, firebase, lambda: projeto)
    monkeypatch.setitem(app.dependency_overrides, repositorio, lambda: repo)
    with TestClient(app) as cliente:
        resposta = cliente.post(
            "/animais",
            json={"id": "pet-1", "nome": "Lua", "especie": "Gato"},
            headers={"Authorization": "Bearer teste"},
        )
    assert resposta.status_code == 200
    assert resposta.json()["id"] == "pet-1"
    assert chamadas == ["salvou", "notificou"]


def test_fcm_exige_ativacao_e_respeita_emulador(monkeypatch):
    enviar = Mock()
    monkeypatch.setattr("adota.notificacoes.messaging.send", enviar)
    monkeypatch.delenv("ADOTA_FCM", raising=False)
    notificar_novo_animal(SimpleNamespace(demo=False), "pet")
    monkeypatch.setenv("ADOTA_FCM", "1")
    notificar_novo_animal(SimpleNamespace(demo=True), "pet")
    enviar.assert_not_called()


def test_todas_as_rotas_de_escrita_bloqueadas_na_homologacao(monkeypatch):
    monkeypatch.setenv("ADOTA_SOMENTE_LEITURA", "1")
    repo = Mock(side_effect=AssertionError("Escrita não permitida"))
    monkeypatch.setitem(app.dependency_overrides, repositorio, repo)
    rotas = [
        ("PUT", "/animais/pet"), ("PATCH", "/animais/pet/adocao"),
        ("POST", "/fotos"), ("DELETE", "/fotos/" + "a" * 32),
        ("POST", "/admin/usuarios/usuario/bloquear"),
        ("POST", "/admin/animais/pet/arquivar"),
        ("POST", "/admin/denuncias/denuncia/resolver"),
    ]
    with TestClient(app) as cliente:
        for metodo, rota in rotas:
            resposta = cliente.request(metodo, rota)
            assert resposta.status_code == 503
            assert resposta.headers["Cache-Control"] == "no-store"
    repo.assert_not_called()
