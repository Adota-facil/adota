import logging
import os
from datetime import date, datetime, timezone
from functools import lru_cache
from contextlib import asynccontextmanager
from typing import Annotated

from fastapi import BackgroundTasks, Depends, FastAPI, Path, Query, Request
from fastapi.concurrency import run_in_threadpool
from fastapi.exceptions import RequestValidationError
from fastapi.responses import FileResponse, JSONResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from starlette.middleware.cors import CORSMiddleware
from firebase_admin import firestore

from .chat import Chat
from .carrosseis import GrupoCarrossel, adicionar_banner, listar_carrosseis, remover_banner
from .avaliacoes import listar_avaliacoes
from .infra import Firebase
from .media import LIMITE_FOTO, Fotos, verificar_cloudinary
from .notificacoes import notificar_novo_animal, notificar_nova_mensagem, registrar_dispositivo, remover_dispositivo
from .repositorios import Repositorio
from .schemas import DispositivoPush, AbrirConversa, EnviarMensagem, Adocao, AnimalDados, AnimalNovo, ErroAdota, GrupoAdmin, Identificador, Motivo
from .servicos import contato, definir_bloqueio, excluir_conta, indicadores

logger = logging.getLogger(__name__)


@asynccontextmanager
async def ciclo_de_vida(app):
    if os.environ.get("ADOTA_VERIFICAR_CLOUDINARY") == "1":
        estado = await run_in_threadpool(verificar_cloudinary)
        logging.getLogger("uvicorn.error").info("Verificacao Cloudinary: %s", estado)
    if os.environ.get("ADOTA_DIAGNOSTICO_MIDIA") == "1" and os.environ.get("ADOTA_SOMENTE_LEITURA") == "1":
        from .migrar_cloudinary import inventario, testar_midia_sintetica
        log = logging.getLogger("uvicorn.error")
        try:
            projeto = firebase()
            if not projeto.demo:
                resumo = await run_in_threadpool(inventario, projeto.db)
                log.info("Inventario de midia (somente leitura): %s", resumo)
                if verificar_cloudinary() == "ok":
                    resultado = await run_in_threadpool(testar_midia_sintetica)
                    log.info("Teste sintetico Cloudinary: %s", resultado)
        except Exception as erro:
            log.warning("Diagnostico de midia indisponivel: %s", type(erro).__name__)
    yield


app = FastAPI(title="API do Adota Fácil", version="1.0.0", lifespan=ciclo_de_vida)
origens = [origem.strip() for origem in os.environ.get("ADOTA_CORS_ORIGINS", "").split(",") if origem.strip()]
if origens:
    app.add_middleware(CORSMiddleware, allow_origins=origens,
                       allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE"],
                       allow_headers=["Authorization", "Content-Type"])

bearer = HTTPBearer(auto_error=False)
IdRota = Annotated[Identificador, Path()]
IdFoto = Annotated[str, Path(pattern=r"^[a-f0-9]{32}$")]


@lru_cache
def firebase():
    return Firebase()


@lru_cache
def repositorio():
    return Repositorio(firebase().db)


def midias(repo=Depends(repositorio), projeto=Depends(firebase)):
    return Fotos(repo, projeto.demo)


def token(credencial: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)], projeto=Depends(firebase)):
    if not credencial or credencial.scheme.lower() != "bearer":
        raise ErroAdota(401, "Autenticação necessária.")
    return projeto.verificar(credencial.credentials)


def usuario(claims=Depends(token), repo=Depends(repositorio)):
    perfil = repo.perfil(claims["uid"])
    if perfil.get("bloqueado") is True or perfil.get("exclusaoPendente") is True:
        raise ErroAdota(403, "Conta indisponível.")
    return claims


def administrador(claims=Depends(usuario)):
    if claims.get("admin") is not True:
        raise ErroAdota(403, "Acesso administrativo necessário.")
    return claims


@app.exception_handler(ErroAdota)
def erro_adota(request, erro):
    return JSONResponse(status_code=erro.status, content={"erro": erro.mensagem},
                        headers={"Cache-Control": "no-store"})


@app.exception_handler(RequestValidationError)
def entrada_invalida(request, erro):
    return JSONResponse(status_code=422, content={"erro": "Dados de entrada inválidos."})


@app.exception_handler(Exception)
def erro_inesperado(request, erro):
    logger.error("Falha ao processar operação: %s", type(erro).__name__)
    return JSONResponse(status_code=503, content={"erro": "Serviço temporariamente indisponível."})


@app.middleware("http")
async def sem_cache(request, call_next):
    if os.environ.get("ADOTA_SOMENTE_LEITURA") == "1" and request.method not in {"GET", "HEAD", "OPTIONS"}:
        return JSONResponse(status_code=503, content={"erro": "Homologação em modo somente leitura."},
                            headers={"Cache-Control": "no-store"})
    resposta = await call_next(request)
    if not request.url.path.startswith("/midias/"):
        resposta.headers["Cache-Control"] = "no-store"
    return resposta


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/animais")
def listar_animais(categoria: Annotated[str | None, Query(max_length=120)] = None,
                   cursor: Annotated[Identificador | None, Query()] = None,
                   anunciante: Annotated[Identificador | None, Query()] = None,
                   repo=Depends(repositorio)):
    if categoria and anunciante:
        raise ErroAdota(400, "Use um filtro por vez.")
    return repo.listar_animais(categoria, cursor, anunciante)


@app.get("/meus-animais")
def meus_animais(cursor: Annotated[Identificador | None, Query()] = None,
                 pessoa=Depends(usuario), repo=Depends(repositorio)):
    return repo.listar_animais(None, cursor, pessoa["uid"], incluir_adotados=True)


@app.get("/animais/{id_animal}")
def detalhar(id_animal: IdRota, repo=Depends(repositorio)):
    return repo.animal(id_animal)


@app.get("/animais/{id_animal}/contato")
def contato_anunciante(id_animal: IdRota, _=Depends(usuario), repo=Depends(repositorio)):
    return contato(repo, id_animal)


@app.post("/animais")
def cadastrar(dados: AnimalNovo, tarefas: BackgroundTasks, pessoa=Depends(usuario),
              repo=Depends(repositorio), projeto=Depends(firebase)):
    repo.alterar_animal(pessoa["uid"], dados.id, "criar", dados.model_dump(exclude={"id"}))
    tarefas.add_task(notificar_novo_animal, projeto, dados.id)
    return {"status": "ok", "id": dados.id}


@app.put("/animais/{id_animal}")
def editar(id_animal: IdRota, dados: AnimalDados, pessoa=Depends(usuario), repo=Depends(repositorio)):
    repo.alterar_animal(pessoa["uid"], id_animal, "editar", dados.model_dump())
    return {"status": "ok"}


@app.patch("/animais/{id_animal}/adocao")
def registrar_adocao(id_animal: IdRota, dados: Adocao, pessoa=Depends(usuario), repo=Depends(repositorio)):
    repo.alterar_animal(pessoa["uid"], id_animal, "adocao", dados.model_dump())
    return {"status": "ok"}


@app.delete("/animais/{id_animal}")
def arquivar(id_animal: IdRota, pessoa=Depends(usuario), repo=Depends(repositorio)):
    repo.alterar_animal(pessoa["uid"], id_animal, "arquivar")
    return {"status": "ok"}


@app.post("/conversas")
def abrir_conversa(dados: AbrirConversa, pessoa=Depends(usuario), repo=Depends(repositorio)):
    return Chat(repo.db).abrir(pessoa["uid"], dados.petId)


@app.get("/conversas")
def listar_conversas(cursor: Annotated[Identificador | None, Query()] = None,
                     pessoa=Depends(usuario), repo=Depends(repositorio)):
    return Chat(repo.db).listar(pessoa["uid"], cursor)


@app.get("/conversas/{conversa}/mensagens")
def listar_mensagens(conversa: IdRota, cursor: Annotated[Identificador | None, Query()] = None,
                     depois: Annotated[Identificador | None, Query()] = None,
                     pessoa=Depends(usuario), repo=Depends(repositorio)):
    return Chat(repo.db).mensagens(pessoa["uid"], conversa, cursor, depois)


@app.post("/conversas/{conversa}/mensagens")
def enviar_mensagem(conversa: IdRota, dados: EnviarMensagem, tarefas: BackgroundTasks,
                     pessoa=Depends(usuario), repo=Depends(repositorio), projeto=Depends(firebase)):
    return Chat(repo.db).enviar(pessoa["uid"], conversa, dados.id, dados.texto,
                                apos_envio=lambda uid: tarefas.add_task(notificar_nova_mensagem, projeto, uid))


@app.put("/dispositivos/push")
def cadastrar_dispositivo(dados: DispositivoPush, pessoa=Depends(usuario), repo=Depends(repositorio)):
    return registrar_dispositivo(repo.db, pessoa["uid"], dados.token)


@app.post("/dispositivos/push/remover")
def descadastrar_dispositivo(dados: DispositivoPush, pessoa=Depends(token), repo=Depends(repositorio)):
    return remover_dispositivo(repo.db, pessoa["uid"], dados.token)


@app.get("/anunciantes/{uid}/avaliacoes")
def avaliacoes_anunciante(uid: IdRota, cursor: Annotated[Identificador | None, Query()] = None,
                          repo=Depends(repositorio)):
    return listar_avaliacoes(repo.db, uid, cursor)


@app.post("/conversas/{conversa}/denunciar")
def denunciar_conversa(conversa: IdRota, dados: Motivo, pessoa=Depends(usuario), repo=Depends(repositorio)):
    return Chat(repo.db).denunciar(pessoa["uid"], conversa, dados.motivo)


@app.get("/dashboard/resumo")
def resumo(inicio: date | None = None, fim: date | None = None,
           especie: Annotated[str | None, Query(max_length=120)] = None,
           localizacao: Annotated[str | None, Query(max_length=120)] = None,
           _=Depends(administrador), repo=Depends(repositorio)):
    return indicadores(*repo.dados_indicadores(), inicio, fim, especie, localizacao)


@app.get("/carrosseis")
def carrosseis(repo=Depends(repositorio)):
    return listar_carrosseis(repo.db)


@app.post("/admin/carrosseis/{grupo}")
async def enviar_banner(grupo: GrupoCarrossel, request: Request,
                        operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    dados = bytearray()
    async for parte in request.stream():
        if len(dados) + len(parte) > LIMITE_FOTO:
            raise ErroAdota(413, "A foto deve ter até 5 MB.")
        dados.extend(parte)
    return await run_in_threadpool(adicionar_banner, repo.db, grupo, operador["uid"], bytes(dados), projeto.demo)


@app.delete("/admin/carrosseis/{grupo}/{id_foto}")
def excluir_banner(grupo: GrupoCarrossel, id_foto: IdFoto,
                   operador=Depends(administrador), repo=Depends(repositorio)):
    return remover_banner(repo.db, grupo, operador["uid"], id_foto)


@app.get("/admin/{grupo}")
def registros(grupo: GrupoAdmin, cursor: Annotated[Identificador | None, Query()] = None,
              _=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    resultado = repo.listar_admin(grupo.value, cursor)
    if grupo is GrupoAdmin.usuarios and resultado["itens"]:
        contas = {u.uid: u for u in projeto.contas([r["id"] for r in resultado["itens"]])}
        for entrada in resultado["itens"]:
            conta = contas.get(entrada["id"])
            entrada.update(
                bloqueado=entrada.get("bloqueado") is True or bool(conta and conta.disabled),
                administrador=bool(conta and (conta.custom_claims or {}).get("admin") is True),
                contaInexistente=conta is None,
            )
    return resultado


@app.post("/admin/usuarios/{uid}/{acao}")
def moderar_usuario(uid: IdRota, acao: Annotated[str, Path(pattern="^(bloquear|desbloquear)$")],
                    dados: Motivo, operador=Depends(administrador),
                    repo=Depends(repositorio), projeto=Depends(firebase)):
    definir_bloqueio(repo, projeto, operador["uid"], uid, acao == "bloquear", dados.motivo)
    return {"status": "ok"}


@app.post("/admin/animais/{id_animal}/arquivar")
def moderar_pet(id_animal: IdRota, dados: Motivo, operador=Depends(administrador), repo=Depends(repositorio)):
    repo.alterar_animal(operador["uid"], id_animal, "moderar", motivo=dados.motivo)
    return {"status": "ok"}


@app.post("/admin/denuncias/{id_denuncia}/resolver")
def moderar_denuncia(id_denuncia: IdRota, dados: Motivo, operador=Depends(administrador), repo=Depends(repositorio)):
    repo.resolver_denuncia(operador["uid"], id_denuncia, dados.motivo)
    return {"status": "ok"}


@app.post("/fotos")
async def enviar_foto(request: Request, animal: Annotated[Identificador, Query()],
                      pessoa=Depends(usuario), fotos=Depends(midias)):
    dados = bytearray()
    async for parte in request.stream():
        if len(dados) + len(parte) > LIMITE_FOTO:
            raise ErroAdota(413, "A foto deve ter até 5 MB.")
        dados.extend(parte)
    origem = os.environ.get("ADOTA_DEMO_MEDIA_URL", "http://10.0.2.2:8000").rstrip("/")
    return await run_in_threadpool(fotos.enviar, pessoa["uid"], animal, bytes(dados), origem)


@app.delete("/fotos/{id_foto}")
def descartar_foto(id_foto: IdFoto, pessoa=Depends(usuario), fotos=Depends(midias)):
    fotos.descartar(pessoa["uid"], id_foto)
    return {"status": "ok"}


@app.get("/midias/{id_foto}", include_in_schema=False)
def ler_midia_demo(id_foto: IdFoto, fotos=Depends(midias)):
    arquivo = fotos.pasta / f"{id_foto}.jpg"
    if not fotos.demo or not arquivo.is_file():
        raise ErroAdota(404, "Foto indisponível.")
    return FileResponse(arquivo, media_type="image/jpeg")


@app.post("/contas/excluir")
def remover_conta(pessoa=Depends(token), repo=Depends(repositorio), fotos=Depends(midias), projeto=Depends(firebase)):
    agora = datetime.now(timezone.utc).timestamp()
    autenticacao = pessoa.get("auth_time")
    if not isinstance(autenticacao, (int, float)) or not 0 <= agora - autenticacao <= 300:
        raise ErroAdota(401, "Confirme sua identidade novamente.")
    excluir_conta(repo, fotos, projeto, pessoa["uid"])
    return {"status": "ok"}


from .gestao_assistida import (CriarPerfil, EditarPerfil, CriarPet, EditarPet,
    consultar_perfil, editar_perfil, criar_perfil, consultar_pet, salvar_pet, tutor_ativo)


@app.get("/admin/usuarios/{uid}/perfil")
def perfil_admin(uid: IdRota, _=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    return consultar_perfil(repo, projeto, uid)


@app.patch("/admin/usuarios/{uid}/perfil")
def corrigir_perfil(uid: IdRota, dados: EditarPerfil, operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    editar_perfil(repo, projeto, operador["uid"], uid, dados)
    return {"status": "ok"}


@app.post("/admin/usuarios/cadastrar")
def cadastrar_perfil(dados: CriarPerfil, operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    return criar_perfil(repo, projeto, operador["uid"], dados)


@app.get("/admin/animais/{id_animal}/detalhes")
def detalhe_admin(id_animal: IdRota, _=Depends(administrador), repo=Depends(repositorio)):
    return consultar_pet(repo, id_animal)


@app.put("/admin/animais/{id_animal}/editar")
def editar_pet_admin(id_animal: IdRota, dados: EditarPet, operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    return salvar_pet(repo, projeto, operador["uid"], id_animal, dados)


@app.post("/admin/animais/cadastrar")
def cadastrar_pet_admin(dados: CriarPet, tarefas: BackgroundTasks, operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase)):
    resultado = salvar_pet(repo, projeto, operador["uid"], dados.id, dados, tutor=dados.tutor)
    tarefas.add_task(notificar_novo_animal, projeto, dados.id)
    return resultado


@app.post("/admin/animais/fotos")
async def foto_admin(request: Request, animal: Annotated[Identificador, Query()], tutor: Annotated[Identificador, Query()],
                     autorizado: Annotated[bool, Query()],
                     operador=Depends(administrador), repo=Depends(repositorio), projeto=Depends(firebase), fotos=Depends(midias)):
    if not autorizado:
        raise ErroAdota(400, "Confirme autorização do tutor.")
    tutor_ativo(repo, projeto, tutor)
    dados = bytearray()
    async for parte in request.stream():
        if len(dados) + len(parte) > LIMITE_FOTO:
            raise ErroAdota(413, "A foto deve ter até 5 MB.")
        dados.extend(parte)
    origem = os.environ.get("ADOTA_DEMO_MEDIA_URL", "http://10.0.2.2:8000").rstrip("/")
    resultado = await run_in_threadpool(fotos.enviar, tutor, animal, bytes(dados), origem)
    repo.db.collection("auditoriaAdmin").document().create({"acao": "enviar_foto_assistida",
        "adminId": operador["uid"], "alvoId": animal, "motivo": "Envio de foto assistido autorizado",
        "status": "concluido", "criadoEm": firestore.SERVER_TIMESTAMP})
    return resultado


from .documentacao import configurar_documentacao

configurar_documentacao(app)
