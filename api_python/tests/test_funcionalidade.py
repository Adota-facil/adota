"""Testes de contrato HTTP e autorização, com dados e serviços sintéticos."""
from unittest.mock import ANY, Mock

import pytest
from fastapi.testclient import TestClient

from adota.main import app, firebase, midias, repositorio
from adota.schemas import ErroAdota


def fornecer(objeto):
    def resolver():
        return objeto
    return resolver


@pytest.fixture
def ambiente(monkeypatch):
    repo = Mock()
    repo.perfil.return_value = {"tipo": "anunciante"}
    projeto = Mock(demo=True)
    projeto.verificar.return_value = {"uid": "tutor-teste"}
    for nome in ("ADOTA_SOMENTE_LEITURA", "ADOTA_VERIFICAR_CLOUDINARY",
                 "ADOTA_DIAGNOSTICO_MIDIA", "ADOTA_FCM"):
        monkeypatch.delenv(nome, raising=False)
    for dependencia, objeto in ((repositorio, repo), (firebase, projeto), (midias, Mock())):
        monkeypatch.setitem(app.dependency_overrides, dependencia, fornecer(objeto))
    with TestClient(app) as cliente:
        yield cliente, repo, projeto


TOKEN = {"Authorization": "Bearer token-ficticio"}


def test_catalogo_detalhe_e_paginacao(ambiente):
    cliente, repo, projeto = ambiente
    animal = {"id": "lua", "nome": "Lua", "especie": "Gato", "adotado": False}
    repo.listar_animais.return_value = {"itens": [animal], "proximo": "lua"}
    repo.animal.return_value = animal
    assert cliente.get("/health").json() == {"status": "ok"}
    r = cliente.get("/animais", params={"categoria": "Gato"})
    assert r.status_code == 200 and r.json()["itens"] == [animal]
    assert r.headers["Cache-Control"] == "no-store"
    repo.listar_animais.return_value = {"itens": [], "proximo": None}
    assert cliente.get("/animais", params={"categoria": "Gato", "cursor": r.json()["proximo"]}).json()["itens"] == []
    repo.listar_animais.assert_called_with("Gato", "lua", None)
    assert cliente.get("/animais/lua").json() == animal
    repo.animal.side_effect = ErroAdota(404, "Animal não encontrado.")
    assert cliente.get("/animais/inexistente").status_code == 404
    chamadas = repo.listar_animais.call_count
    assert cliente.get("/animais", params={"categoria": "Gato", "anunciante": "tutor"}).status_code == 400
    assert repo.listar_animais.call_count == chamadas
    projeto.verificar.assert_not_called()


def test_anuncios_usam_identidade_e_validam_operacoes(ambiente):
    cliente, repo, _ = ambiente
    repo.listar_animais.return_value = {"itens": [], "proximo": None}
    assert cliente.get("/meus-animais").status_code == 401
    assert cliente.get("/meus-animais", headers=TOKEN).status_code == 200
    repo.listar_animais.assert_called_once_with(None, None, "tutor-teste", incluir_adotados=True)
    dados = {"id": "lua", "nome": "Lua", "especie": "Gato"}
    assert cliente.post("/animais", headers=TOKEN, json={**dados, "anuncianteId": "outro"}).status_code == 422
    assert cliente.patch("/animais/lua/adocao", headers=TOKEN, json={"adotado": "true"}).status_code == 422
    repo.alterar_animal.assert_not_called()
    assert cliente.post("/animais", headers=TOKEN, json=dados).status_code == 200
    assert repo.alterar_animal.call_args.args[:3] == ("tutor-teste", "lua", "criar")
    assert cliente.put("/animais/lua", headers=TOKEN, json={"nome": "Lua editada", "especie": "Gato"}).status_code == 200
    assert repo.alterar_animal.call_args.args[:3] == ("tutor-teste", "lua", "editar")
    assert cliente.patch("/animais/lua/adocao", headers=TOKEN, json={"adotado": True}).status_code == 200
    repo.alterar_animal.assert_called_with("tutor-teste", "lua", "adocao", {"adotado": True})
    assert cliente.delete("/animais/lua", headers=TOKEN).status_code == 200
    repo.alterar_animal.assert_called_with("tutor-teste", "lua", "arquivar")


@pytest.mark.parametrize("perfil", [{"bloqueado": True}, {"exclusaoPendente": True}])
def test_conta_indisponivel_nao_consulta_catalogo_privado(ambiente, perfil):
    cliente, repo, _ = ambiente
    repo.perfil.return_value = perfil
    assert cliente.get("/meus-animais", headers=TOKEN).status_code == 403
    repo.listar_animais.assert_not_called()


def test_chat_encaminha_apenas_uid_do_token_e_valida_mensagem(ambiente, monkeypatch):
    cliente, repo, _ = ambiente
    chat = Mock()
    chat.listar.return_value = {"itens": [], "proximo": None}
    chat.enviar.return_value = {"status": "ok"}
    factory = Mock(return_value=chat)
    monkeypatch.setattr("adota.main.Chat", factory)
    assert cliente.get("/conversas").status_code == 401
    assert cliente.get("/conversas", headers=TOKEN).status_code == 200
    chat.listar.assert_called_once_with("tutor-teste", None)
    assert cliente.post("/conversas/conversa/mensagens", headers=TOKEN,
                        json={"id": "invalido", "texto": "Olá"}).status_code == 422
    chat.enviar.assert_not_called()
    r = cliente.post("/conversas/conversa/mensagens", headers=TOKEN,
                     json={"id": "a" * 32, "texto": "Olá"})
    assert r.status_code == 200
    chat.enviar.assert_called_once_with("tutor-teste", "conversa", "a" * 32, "Olá", apos_envio=ANY)
    factory.assert_called_with(repo.db)


def test_admin_nega_usuario_comum_e_aceita_claim_real_booleana(ambiente):
    cliente, repo, projeto = ambiente
    repo.listar_admin.return_value = {"itens": [], "proximo": None}
    for claims in ({"uid": "tutor"}, {"uid": "tutor", "admin": "true"}):
        projeto.verificar.return_value = claims
        assert cliente.get("/admin/animais", headers=TOKEN).status_code == 403
    repo.listar_admin.assert_not_called()
    projeto.verificar.return_value = {"uid": "admin-teste", "admin": True}
    assert cliente.get("/admin/animais", headers=TOKEN).status_code == 200
    repo.listar_admin.assert_called_once_with("animais", None)
