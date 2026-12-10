from unittest.mock import MagicMock
from adota.repositorios import Repositorio, CAMPOS_ADMIN
from adota.schemas import GrupoAdmin


def test_arquivados_consulta_colecao_correta_com_projecao():
    db = MagicMock()
    consulta = db.collection.return_value.select.return_value.order_by.return_value
    consulta.limit.return_value.stream.return_value = []
    assert Repositorio(db).listar_admin(GrupoAdmin.arquivados.value, None) == {"itens": [], "proximo": None}
    db.collection.assert_called_once_with("animaisArquivados")
    db.collection.return_value.select.assert_called_once_with(CAMPOS_ADMIN["arquivados"])
    assert "arquivadoEm" in CAMPOS_ADMIN["arquivados"]


def test_projecao_usuarios_nao_expoe_dados_privados():
    assert "tipoAnunciante" in CAMPOS_ADMIN["usuarios"]
    assert not {"email", "telefone", "fotoBase64", "favoritos"}.intersection(CAMPOS_ADMIN["usuarios"])
