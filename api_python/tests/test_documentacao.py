from adota.main import app
from adota.documentacao import ROTAS, TAGS


def test_openapi_documenta_rotas_reais():
    schema = app.openapi()
    assert schema["info"]["version"] == "1.1.0"
    rotas = {(m, p) for p, metodos in schema["paths"].items() for m in metodos}
    assert rotas == set(ROTAS)
    assert {t["name"] for t in schema["tags"]} == {t["name"] for t in TAGS}
    for metodos in schema["paths"].values():
        for op in metodos.values():
            assert op["tags"] and op["description"]
            assert op["responses"]["503"]["content"]["application/json"]["schema"]["$ref"] == "#/components/schemas/ErroAPI"
            assert "example" in op["responses"]["200"]["content"]["application/json"]


def test_autorizacao_e_upload():
    schema = app.openapi()
    assert not schema["paths"]["/animais"]["get"].get("security")
    for rota, metodo in [("/meus-animais", "get"), ("/conversas", "post"), ("/dashboard/resumo", "get"), ("/admin/{grupo}", "get")]:
        assert schema["paths"][rota][metodo]["security"]
    assert schema["paths"]["/fotos"]["post"]["requestBody"]["content"]["application/octet-stream"]["schema"]["format"] == "binary"
    assert app.swagger_ui_parameters["persistAuthorization"] is False
    assert app.swagger_ui_parameters["supportedSubmitMethods"] == ["get"]


def test_grupos_administrativos_atualizados():
    schema = app.openapi()
    grupos = schema["components"]["schemas"]["GrupoAdmin"]["enum"]
    assert set(grupos) == {"usuarios", "animais", "arquivados", "denuncias", "auditoria"}
    assert "arquivados" in schema["paths"]["/admin/{grupo}"]["get"]["description"]
