import pytest
from pydantic import ValidationError
from unittest.mock import MagicMock
from fastapi.testclient import TestClient

from adota.main import app, token, usuario, administrador, repositorio, firebase, midias
from adota.gestao_assistida import CriarPerfil, CriarPet, EditarPerfil, EditarPet, conta_comum
from adota.schemas import ErroAdota

PERFIL = {"nome": "Exemplo", "telefone": "87999990000", "cidade": "Garanhuns", "estado": "PE", "tipo": "adotante"}
PET = {"nome": "Lua", "especie": "Gato"}
MOTIVO = "Cadastro autorizado"

def test_restringe_campos_e_exige_autorizacao():
    with pytest.raises(ValidationError):
        EditarPerfil(perfil={**PERFIL, "admin": True}, motivo=MOTIVO)
    with pytest.raises(ValidationError):
        CriarPerfil(email="teste@example.org", perfil=PERFIL, motivo=MOTIVO, autorizado=False)
    with pytest.raises(ValidationError):
        CriarPet(id="pet", tutor="tutor", animal=PET, motivo=MOTIVO, autorizado=False)
    with pytest.raises(ValidationError):
        EditarPet(animal={**PET, "anuncianteId": "outro"}, motivo=MOTIVO)
    assert "fotoUrl" not in EditarPet(animal=PET, motivo=MOTIVO).animal.model_dump(exclude_unset=True)

def test_nao_edita_admin():
    projeto = MagicMock()
    projeto.conta.return_value.custom_claims = {"admin": True}
    with pytest.raises(ErroAdota) as e:
        conta_comum(projeto, "uid")
    assert e.value.status == 403

def test_rotas_assistidas_requerem_claim_admin():
    app.dependency_overrides[usuario] = lambda: {"uid":"comum", "admin": False}
    app.dependency_overrides[repositorio] = lambda: MagicMock()
    app.dependency_overrides[firebase] = lambda: MagicMock()
    app.dependency_overrides[midias] = lambda: MagicMock()
    try:
        with TestClient(app) as c:
            for metodo, url, corpo in [
                ("GET", "/admin/usuarios/uid/perfil", None),
                ("PATCH", "/admin/usuarios/uid/perfil", {"perfil": PERFIL, "motivo": MOTIVO}),
                ("POST", "/admin/usuarios/cadastrar", {"email":"teste@example.org", "perfil": PERFIL, "motivo": MOTIVO,"autorizado": True}),
                ("GET", "/admin/animais/pet/detalhes", None),
                ("PUT", "/admin/animais/pet/editar", {"animal": PET, "motivo": MOTIVO}),
                ("POST", "/admin/animais/cadastrar", {"id":"pet", "tutor":"tutor", "animal":PET, "motivo":MOTIVO, "autorizado":True}),
            ]:
                assert c.request(metodo, url, json=corpo).status_code == 403
    finally:
        for dep in (usuario, repositorio, firebase, midias):
            app.dependency_overrides.pop(dep, None)
