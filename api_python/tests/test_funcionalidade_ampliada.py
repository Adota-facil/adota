"""Regressão complementar de autorização, isolada de serviços externos."""
import re
from unittest.mock import Mock
import pytest
from fastapi.routing import APIRoute
from fastapi.testclient import TestClient
from adota.main import app, firebase, repositorio, midias
from adota.schemas import ErroAdota

PUBLICAS = {("GET", p) for p in ("/health", "/animais", "/animais/{id_animal}", "/anunciantes/{uid}/avaliacoes", "/carrosseis", "/midias/{id_foto}")}
ROTAS = sorted((m, r.path) for r in app.routes if isinstance(r, APIRoute) for m in r.methods)
PRIVADAS = [(m, p) for m,p in ROTAS if (m,p) not in PUBLICAS]
ADM = [(m,p) for m,p in PRIVADAS if p.startswith(("/admin/", "/dashboard/"))]

def caminho(p):
    return re.sub(r"\{([^}]+)\}", lambda m: {"id_foto":"a"*32,"grupo":"animais","acao":"bloquear"}.get(m.group(1), "sintetico"), p)

@pytest.fixture
def ambiente(monkeypatch):
    for nome in ("ADOTA_SOMENTE_LEITURA","ADOTA_VERIFICAR_CLOUDINARY","ADOTA_DIAGNOSTICO_MIDIA","ADOTA_FCM"):
        monkeypatch.delenv(nome, raising=False)
    repo = Mock()
    repo.perfil.return_value = {"tipo":"anunciante"}
    projeto = Mock(demo=True)
    projeto.verificar.return_value = {"uid":"tutor-sintetico","admin":False}
    fotos = Mock()
    for dep, obj in ((repositorio,repo),(firebase,projeto),(midias,fotos)):
        def factory(obj):
            def resolve():
                return obj
            return resolve
        monkeypatch.setitem(app.dependency_overrides, dep, factory(obj))
    monkeypatch.setattr("adota.main.Firebase", Mock(side_effect=AssertionError("Firebase real proibido")))
    with TestClient(app) as client:
        yield client,repo,projeto,fotos

@pytest.mark.parametrize("metodo,rota", PRIVADAS, ids=[f"{m} {p}" for m,p in PRIVADAS])
def test_rota_privada_recusa_sem_token(ambiente, metodo, rota):
    c,repo,projeto,fotos=ambiente
    r=c.request(metodo,caminho(rota))
    assert r.status_code==401, (metodo,rota,r.status_code)
    assert "erro" in r.json()
    assert not repo.mock_calls and not fotos.mock_calls and not projeto.verificar.called

@pytest.mark.parametrize("metodo,rota", ADM, ids=[f"{m} {p}" for m,p in ADM])
def test_rota_admin_recusa_usuario_comum(ambiente, metodo, rota):
    c,repo,projeto,fotos=ambiente
    r=c.request(metodo,caminho(rota),headers={"Authorization":"Bearer teste"})
    assert r.status_code==403, (metodo,rota,r.status_code)
    assert "erro" in r.json()
    assert [x[0] for x in repo.mock_calls]==["perfil"] and not fotos.mock_calls

@pytest.mark.parametrize("url,status", [("/animais?categoria=Gato&anunciante=tutor",400),("/animais?categoria="+"a"*121,422),("/animais?cursor="+"a"*151,422),("/animais/"+"a"*151,422)])
def test_catalogo_recusa_filtros_invalidos(ambiente,url,status):
    c,repo,_,_=ambiente
    r=c.get(url)
    assert r.status_code==status and "erro" in r.json()
    repo.listar_animais.assert_not_called()
    repo.animal.assert_not_called()

def test_sessao_invalida_nao_consulta_perfil(ambiente):
    c,repo,projeto,_=ambiente
    projeto.verificar.side_effect=ErroAdota(401,"Token inválido.")
    assert c.get("/meus-animais",headers={"Authorization":"Bearer invalido"}).status_code==401
    repo.perfil.assert_not_called()
