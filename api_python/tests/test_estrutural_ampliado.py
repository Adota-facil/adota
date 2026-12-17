"""Validação cruzada, por operação, entre OpenAPI e dependências de autorização."""
from fastapi.routing import APIRoute
import pytest
from adota.main import app, token, administrador

ROTAS = sorted((m,r.path,r) for r in app.routes if isinstance(r,APIRoute) and r.include_in_schema for m in r.methods)
def dependencias(no):
    return {f.call for f in no.dependencies} | {fn for f in no.dependencies for fn in dependencias(f)}

@pytest.mark.parametrize("metodo,caminho,rota",ROTAS,ids=[f"{m} {p}" for m,p,r in ROTAS])
def test_contrato_openapi_reflete_autorizacao_e_erros(metodo,caminho,rota):
    op=app.openapi()["paths"][caminho][metodo.lower()]
    deps=dependencias(rota.dependant)
    assert bool(op.get("security"))==(token in deps)
    assert (administrador in deps)==caminho.startswith(("/admin/","/dashboard/"))
    assert {"400","422","503","200"} <= set(op["responses"])
    if token in deps:
        assert {"401","403"} <= set(op["responses"])
    if metodo not in {"GET","HEAD","OPTIONS"}:
        assert "409" in op["responses"]
    for codigo,resposta in op["responses"].items():
        if codigo!="200":
            assert resposta["content"]["application/json"]["schema"]["$ref"]=="#/components/schemas/ErroAPI"
