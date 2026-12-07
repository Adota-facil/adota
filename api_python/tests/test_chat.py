import base64
import os

import pytest
from adota.chat import cifrar, decifrar
from adota.schemas import ErroAdota, EnviarMensagem


def test_mensagem_cifrada_e_autenticada(monkeypatch):
    monkeypatch.setenv("ADOTA_CHAT_KEY_V1", base64.b64encode(os.urandom(32)).decode())
    texto = "Olá, gostaria de adotar!"
    dados = {**cifrar(texto, "conversa", "mensagem", "autor"), "autorId": "autor"}
    assert texto not in str(dados)
    assert decifrar(dados, "conversa", "mensagem") == texto
    assert cifrar(texto, "conversa", "mensagem", "autor")["nonce"] != dados["nonce"]
    for conversa, mensagem, autor in [("outra", "mensagem", "autor"), ("conversa", "outra", "autor"),
                                      ("conversa", "mensagem", "terceiro")]:
        with pytest.raises(ErroAdota):
            decifrar({**dados, "autorId": autor}, conversa, mensagem)


def test_chave_ausente_ou_invalida_falha_fechado(monkeypatch):
    for valor in ["", "invalida", base64.b64encode(b"curta").decode()]:
        monkeypatch.setenv("ADOTA_CHAT_KEY_V1", valor)
        with pytest.raises(ErroAdota) as e:
            cifrar("texto", "c", "m", "u")
        assert e.value.status == 503


def test_mensagem_valida_tamanho_e_campos():
    from pydantic import ValidationError
    for dados in [{"id": "a"*32, "texto": " "}, {"id": "a"*32, "texto": "x"*2001},
                  {"id": "a"*32, "texto": "oi", "autorId": "outro"}]:
        with pytest.raises(ValidationError):
            EnviarMensagem(**dados)
