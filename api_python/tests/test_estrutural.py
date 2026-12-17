"""Inspeção estrutural (caixa branca): rotas, dependências e arquitetura."""
import ast
import re
from collections import Counter
from pathlib import Path
from unittest.mock import Mock

from fastapi.routing import APIRoute
from fastapi.testclient import TestClient

from adota.main import administrador, app, firebase, repositorio, token, usuario
from adota.schemas import Adocao, AnimalDados, AnimalNovo, EnviarMensagem, Motivo

PUBLICAS = {
    ("GET", "/health"), ("GET", "/animais"), ("GET", "/animais/{id_animal}"),
    ("GET", "/anunciantes/{uid}/avaliacoes"), ("GET", "/carrosseis"), ("GET", "/midias/{id_foto}"),
}


def rotas_http():
    return [(metodo, rota) for rota in app.routes if isinstance(rota, APIRoute)
            for metodo in rota.methods]


def dependencias(no):
    return {filho.call for filho in no.dependencies} | {
        funcao for filho in no.dependencies for funcao in dependencias(filho)
    }


def test_rotas_unicas_e_identificadores_openapi_unicos():
    chaves = [(metodo, rota.path) for metodo, rota in rotas_http()]
    assert all(total == 1 for total in Counter(chaves).values())
    operacoes = [op["operationId"] for metodos in app.openapi()["paths"].values()
                 for op in metodos.values()]
    assert len(operacoes) == len(set(operacoes))
    assert len(operacoes) == sum(rota.include_in_schema for _, rota in rotas_http())


def test_todas_as_rotas_privadas_incluem_dependencia_de_identidade_e_admin():
    for metodo, rota in rotas_http():
        deps = dependencias(rota.dependant)
        chave = (metodo, rota.path)
        if chave in PUBLICAS:
            assert token not in deps, chave
        else:
            assert token in deps, chave
            if rota.path in ("/contas/excluir", "/dispositivos/push/remover"):
                assert usuario not in deps, chave
            else:
                assert usuario in deps, chave
        se_admin = rota.path.startswith(("/admin/", "/dashboard/"))
        assert (administrador in deps) == se_admin, chave


def test_schemas_de_mutacao_nao_permitem_campos_extras():
    for classe in (AnimalDados, AnimalNovo, Adocao, EnviarMensagem, Motivo):
        assert classe.model_config["extra"] == "forbid", classe.__name__


def test_modo_somente_leitura_bloqueia_todas_as_mutacoes_antes_das_dependencias(monkeypatch):
    monkeypatch.setenv("ADOTA_SOMENTE_LEITURA", "1")
    monkeypatch.delenv("ADOTA_VERIFICAR_CLOUDINARY", raising=False)
    monkeypatch.delenv("ADOTA_DIAGNOSTICO_MIDIA", raising=False)
    proibido = Mock(side_effect=AssertionError("Dependência real não pode ser acessada"))
    monkeypatch.setitem(app.dependency_overrides, firebase, proibido)
    monkeypatch.setitem(app.dependency_overrides, repositorio, proibido)
    with TestClient(app) as cliente:
        for metodo, rota in rotas_http():
            if metodo in {"GET", "HEAD", "OPTIONS"}:
                continue
            caminho = re.sub(r"\{[^}]+\}", "teste", rota.path)
            r = cliente.request(metodo, caminho)
            assert r.status_code == 503, (metodo, caminho, r.status_code)
            assert r.headers["Cache-Control"] == "no-store"
        assert cliente.get("/health").status_code == 200
    proibido.assert_not_called()


def test_camadas_python_sem_ciclos_e_sem_importar_composicao():
    raiz = Path(__file__).resolve().parents[1] / "adota"
    modulos = {p.stem: ast.parse(p.read_text(encoding="utf-8"), filename=p.name)
               for p in raiz.glob("*.py")}
    grafo = {nome: set() for nome in modulos}
    for nome, arvore in modulos.items():
        for no in ast.walk(arvore):
            if isinstance(no, ast.ImportFrom):
                origem = no.module or ""
                if no.level == 1 and origem in modulos:
                    grafo[nome].add(origem)
                elif origem.startswith("adota.") and origem.split(".")[1] in modulos:
                    grafo[nome].add(origem.split(".")[1])
            elif isinstance(no, ast.Import):
                for alias in no.names:
                    if alias.name.startswith("adota.") and alias.name.split(".")[1] in modulos:
                        grafo[nome].add(alias.name.split(".")[1])
        if nome != "main":
            assert "main" not in grafo[nome], nome
    assert not grafo["schemas"], "Schemas não devem importar infraestrutura"
    for no in ast.walk(modulos["schemas"]):
        if isinstance(no, ast.ImportFrom):
            assert not (no.module or "").startswith(("firebase_admin", "google.cloud", "cloudinary"))
        elif isinstance(no, ast.Import):
            assert all(not a.name.startswith(("firebase_admin", "google.cloud", "cloudinary")) for a in no.names)

    visitados = set()

    def visitar(nome, caminho):
        assert nome not in caminho, "Ciclo: " + " -> ".join([*caminho, nome])
        if nome in visitados:
            return
        for dep in grafo[nome]:
            visitar(dep, (*caminho, nome))
        visitados.add(nome)

    for nome in grafo:
        visitar(nome, ())
