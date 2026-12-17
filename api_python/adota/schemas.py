from enum import Enum
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

Identificador = Annotated[str, StringConstraints(pattern=r"^[^/\x00-\x1f\x7f]+$", min_length=1, max_length=150)]
UrlFoto = Annotated[str, StringConstraints(max_length=4096)]
TextoCurto = Annotated[str, StringConstraints(max_length=120)]


class ErroAdota(Exception):
    def __init__(self, status: int, mensagem: str):
        self.status = status
        self.mensagem = mensagem


class AnimalDados(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    nome: Annotated[str, StringConstraints(min_length=1, max_length=180)]
    especie: Annotated[str, StringConstraints(min_length=1, max_length=120)]
    statusSaude: Annotated[str, StringConstraints(max_length=500)] = ""
    idade: TextoCurto = ""
    porte: TextoCurto = ""
    genero: TextoCurto = "macho"
    raca: Annotated[str, StringConstraints(max_length=180)] = ""
    descricao: Annotated[str, StringConstraints(max_length=5000)] = ""
    localizacao: Annotated[str, StringConstraints(max_length=300)] = ""
    fotoUrl: UrlFoto = ""
    fotos: list[UrlFoto] = Field(default_factory=list, max_length=5)


class AnimalNovo(AnimalDados):
    id: Identificador


class Adocao(BaseModel):
    model_config = ConfigDict(extra="forbid")
    adotado: bool = Field(strict=True)


class Motivo(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    motivo: str = Field(min_length=5, max_length=500)


class GrupoAdmin(str, Enum):
    usuarios = "usuarios"
    animais = "animais"
    arquivados = "arquivados"
    denuncias = "denuncias"
    auditoria = "auditoria"


class AbrirConversa(BaseModel):
    model_config = ConfigDict(extra="forbid")
    petId: Identificador


class EnviarMensagem(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    id: Annotated[str, StringConstraints(pattern=r"^[a-f0-9]{32}$")]
    texto: Annotated[str, StringConstraints(min_length=1, max_length=2000)]


class DispositivoPush(BaseModel):
    model_config = ConfigDict(extra="forbid")
    token: Annotated[str, StringConstraints(pattern=r"^[A-Za-z0-9_:\-]+$", min_length=20, max_length=4096)]
