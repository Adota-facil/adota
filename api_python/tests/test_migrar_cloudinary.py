import base64
import io
from unittest.mock import Mock

import pytest
from PIL import Image

from adota.migrar_cloudinary import conferir_url, decodificar, inventario, plano


def foto(cor="red"):
    buffer = io.BytesIO()
    Image.new("RGB", (20, 20), cor).save(buffer, format="PNG")
    return buffer.getvalue()


def b64(dados):
    return base64.b64encode(dados).decode()


def test_plano_preserva_bytes_ordem_e_elimina_repeticoes():
    a, b = foto(), foto("blue")
    dados = {"anuncianteId": "teste", "fotoBase64": b64(a),
             "fotosBase64": [b64(a), b64(b)]}
    assert plano(dados) == [a, b]
    assert dados["fotoBase64"] == b64(a)


def test_plano_nao_modifica_registros_mistos_ou_invalidos():
    with pytest.raises(ValueError, match="url_e_base64"):
        plano({"anuncianteId": "teste", "fotoBase64": b64(foto()),
               "fotoUrl": "https://example.test/foto"})
    with pytest.raises(ValueError, match="proprietario_invalido"):
        plano({"fotoBase64": b64(foto())})
    with pytest.raises(ValueError, match="Base64"):
        decodificar("!!!")
    with pytest.raises(OSError):
        decodificar(b64(b"arquivo invalido"))


def test_inventario_somente_leitura_nao_copia_perfis():
    db = Mock()
    doc = Mock()
    doc.to_dict.return_value = {"anuncianteId": "teste", "fotoBase64": b64(foto())}
    db.collection.return_value.select.return_value.limit.return_value.stream.return_value = [doc]
    resultado = inventario(db)
    assert resultado["animais"]["elegiveis"] == 1
    assert resultado["animais"]["fotos"] == 1
    assert resultado["usuarios"]["base64_revisao_privacidade"] == 1
    assert resultado["animaisArquivados"]["base64_revisao_privacidade"] == 1
    doc.reference.update.assert_not_called()
    db.transaction.assert_not_called()


def test_verificacao_exige_https_cloudinary_e_bytes_identicos(monkeypatch):
    url = "https://res.cloudinary.com/demo/image/upload/teste.png"
    original = foto()
    resposta = Mock()
    resposta.geturl.return_value = url
    resposta.read.return_value = original
    contexto = Mock()
    contexto.__enter__ = Mock(return_value=resposta)
    contexto.__exit__ = Mock(return_value=False)
    abrir = Mock(return_value=contexto)
    monkeypatch.setattr("adota.migrar_cloudinary.urlopen", abrir)
    conferir_url(url, original)
    resposta.read.return_value = b"alterado"
    with pytest.raises(ValueError, match="Integridade"):
        conferir_url(url, original)
    with pytest.raises(ValueError, match="Origem"):
        conferir_url("https://example.test/foto.png", original)


def test_diagnostico_sintetico_sempre_limpa_a_imagem(monkeypatch):
    from adota.migrar_cloudinary import testar_midia_sintetica
    upload = Mock(return_value={"secure_url": "https://res.cloudinary.com/demo/teste.png"})
    remover = Mock(return_value={"result": "ok"})
    conferir = Mock(side_effect=ValueError("cópia não confere"))
    monkeypatch.setattr("cloudinary.uploader.upload", upload)
    monkeypatch.setattr("cloudinary.uploader.destroy", remover)
    monkeypatch.setattr("adota.migrar_cloudinary.conferir_url", conferir)
    assert testar_midia_sintetica() == {"upload": True, "integridade": False, "limpeza": True}
    assert upload.call_args.kwargs["public_id"] == remover.call_args.args[0]
    assert remover.call_args.args[0].startswith("adota-diagnostico/")

def test_backup_encriptado_preserva_campos_e_rejeita_alteracoes(tmp_path, monkeypatch):
    from cryptography.fernet import Fernet
    from adota.migrar_cloudinary import gravar_backup, ler_backup, linha_backup

    monkeypatch.setenv("ADOTA_BACKUP_KEY", Fernet.generate_key().decode())
    original = foto()
    doc = Mock(id="animal-sintetico", update_time="versao-1")
    doc.to_dict.return_value = {"anuncianteId": "dono", "fotoBase64": b64(original), "fotos": []}
    linhas = [linha_backup(doc, [original])]
    arquivo = tmp_path / "fotos.enc"
    gravar_backup(arquivo, "demo-adota-facil", linhas)

    assert b64(original).encode() not in arquivo.read_bytes()
    assert ler_backup(arquivo, "demo-adota-facil") == linhas
    with pytest.raises(FileExistsError):
        gravar_backup(arquivo, "demo-adota-facil", linhas)
    with pytest.raises(ValueError, match="outro projeto"):
        ler_backup(arquivo, "projeto-incorreto")
    arquivo.write_bytes(arquivo.read_bytes()[:-10])
    with pytest.raises(ValueError, match="ilegível"):
        ler_backup(arquivo, "demo-adota-facil")
