import io
from unittest.mock import Mock

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from adota.main import app, firebase, midias, repositorio
from adota.media import Fotos, normalizar_foto
from adota.schemas import ErroAdota
from adota.servicos import indicadores


@pytest.fixture
def controle():
    repo = Mock()
    repo.perfil.return_value = {"tipo": "anunciante"}
    projeto = Mock()
    projeto.verificar.return_value = {"uid": "tutor"}
    fotos = Mock()
    app.dependency_overrides.update({
        repositorio: lambda: repo,
        firebase: lambda: projeto,
        midias: lambda: fotos,
    })
    with TestClient(app) as cliente:
        yield cliente, repo, projeto, fotos
    app.dependency_overrides.clear()


def test_catalogo_publico_paginado(controle):
    cliente, repo, projeto, _ = controle
    repo.listar_animais.return_value = {"itens": [{"id": "pet"}], "proximo": "pet"}
    resposta = cliente.get("/animais", params={"categoria": "Gato", "cursor": "anterior"})
    assert resposta.json() == {"itens": [{"id": "pet"}], "proximo": "pet"}
    repo.listar_animais.assert_called_once_with("Gato", "anterior", None)
    projeto.verificar.assert_not_called()


def test_rota_privada_verifica_sessao_e_bloqueio(controle):
    cliente, repo, _, _ = controle
    assert cliente.patch("/animais/pet/adocao", json={"adotado": True}).status_code == 401
    repo.perfil.return_value = {"bloqueado": True}
    resposta = cliente.patch("/animais/pet/adocao", json={"adotado": True},
                             headers={"Authorization": "Bearer teste"})
    assert resposta.status_code == 403
    repo.alterar_animal.assert_not_called()


def test_cadastro_aceita_apenas_campos_do_anuncio(controle):
    cliente, repo, _, _ = controle
    dados = {"id": "pet", "nome": "Lua", "especie": "Gato"}
    headers = {"Authorization": "Bearer teste"}
    assert cliente.post("/animais", json={**dados, "anuncianteId": "terceiro"}, headers=headers).status_code == 422
    assert cliente.post("/animais", json=dados, headers=headers).status_code == 200
    uid, documento, acao, valores = repo.alterar_animal.call_args.args
    assert (uid, documento, acao) == ("tutor", "pet", "criar")
    assert "anuncianteId" not in valores


def test_indicadores_e_controle_admin(controle):
    cliente, repo, projeto, _ = controle
    headers = {"Authorization": "Bearer teste"}
    assert cliente.get("/dashboard/resumo", headers=headers).status_code == 403
    projeto.verificar.return_value = {"uid": "tutor", "admin": True}
    repo.dados_indicadores.return_value = ([{"especie": "Cão", "adotado": True}], [{}], [], [])
    assert cliente.get("/dashboard/resumo", headers=headers).json()["caes"] == 1
    assert indicadores(*repo.dados_indicadores.return_value)["adocoesSemData"] == 1


def test_upload_exige_sessao_e_limita_tamanho(controle):
    cliente, _, _, fotos = controle
    assert cliente.post("/fotos?animal=pet", content=b"foto").status_code == 401
    headers = {"Authorization": "Bearer teste"}
    assert cliente.post("/fotos", content=b"foto", headers=headers).status_code == 422
    assert cliente.post("/fotos?animal=pet", content=b"x" * (5 * 1024 * 1024 + 1), headers=headers).status_code == 413
    fotos.enviar.return_value = {"id": "f", "url": "https://teste.invalid/f"}
    assert cliente.post("/fotos?animal=pet", content=b"foto", headers=headers).json()["id"] == "f"
    assert fotos.enviar.call_args.args[:3] == ("tutor", "pet", b"foto")


def test_imagem_e_normalizada_e_rejeita_arquivo_invalido():
    foto = io.BytesIO()
    Image.new("RGB", (1800, 800), "blue").save(foto, format="PNG")
    with Image.open(io.BytesIO(normalizar_foto(foto.getvalue()))) as convertida:
        assert convertida.format == "JPEG"
        assert convertida.width == 1600
    with pytest.raises(ErroAdota, match="válida"):
        normalizar_foto(b"nao e uma imagem")

def test_contato_nao_expoe_telefone_de_conta_em_exclusao(controle):
    cliente, repo, _, _ = controle
    repo.animal.return_value = {"anuncianteId": "dono", "adotado": False}
    repo.perfil.side_effect = [
        {"tipo": "adotante"},
        {"tipo": "anunciante", "telefone": "87912345678", "exclusaoPendente": True},
    ]
    resposta = cliente.get("/animais/pet/contato", headers={"Authorization": "Bearer teste"})
    assert resposta.status_code == 404
    assert "87912345678" not in resposta.text


def test_admin_exige_sessao_e_claim_e_bloqueia_conta_em_exclusao(controle):
    cliente, repo, projeto, _ = controle
    cabecalho = {"Authorization": "Bearer teste"}
    assert cliente.get("/admin/usuarios").status_code == 401
    assert cliente.get("/admin/usuarios", headers=cabecalho).status_code == 403
    projeto.verificar.return_value = {"uid": "tutor", "admin": True}
    repo.perfil.return_value = {"exclusaoPendente": True}
    assert cliente.get("/admin/usuarios", headers=cabecalho).status_code == 403
    repo.listar_admin.assert_not_called()

def test_cloudinary_ausente_nao_reserva_midia(monkeypatch):
    monkeypatch.delenv("CLOUDINARY_URL", raising=False)
    repo = Mock()
    foto = io.BytesIO()
    Image.new("RGB", (16, 16), "blue").save(foto, format="JPEG")
    with pytest.raises(ErroAdota, match="não configurado") as erro:
        Fotos(repo, False).enviar("usuario", None, foto.getvalue(), "https://teste.invalid")
    assert erro.value.status == 503
    repo.db.collection.assert_not_called()


def test_cloudinary_exclusao_aceita_arquivo_ja_removido(monkeypatch):
    monkeypatch.setenv("CLOUDINARY_URL", "cloudinary://fake:fake@demo")
    excluir = Mock(return_value={"result": "not found"})
    monkeypatch.setattr("cloudinary.uploader.destroy", excluir)
    Fotos(Mock(), False).apagar_arquivo("id", "adota/teste/id")
    excluir.assert_called_once_with("adota/teste/id", resource_type="image", invalidate=True, timeout=15)


def test_verificar_cloudinary_sem_gravacao(monkeypatch):
    from adota.media import verificar_cloudinary
    ping = Mock(return_value={"status": "ok"})
    monkeypatch.setattr("cloudinary.api.ping", ping)
    monkeypatch.delenv("CLOUDINARY_URL", raising=False)
    assert verificar_cloudinary() == "nao_configurado"
    ping.assert_not_called()
    monkeypatch.setenv("CLOUDINARY_URL", "cloudinary://fake:fake@demo")
    assert verificar_cloudinary() == "ok"
    ping.assert_called_once_with(timeout=10)
    ping.side_effect = RuntimeError("Erro simulado")
    assert verificar_cloudinary() == "falha"
