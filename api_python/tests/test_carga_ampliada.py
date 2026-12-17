"""Carga complementar: transporte ASGI local, sem Firebase/Cloudinary reais."""
import asyncio
import json
import math
from collections import Counter
from time import perf_counter
from unittest.mock import Mock
import httpx
import pytest
from adota.main import app, firebase, repositorio, midias
from adota.schemas import ErroAdota

def factory(obj):
    def resolver():
        return obj
    return resolver

@pytest.fixture
def cenarios(monkeypatch):
    for nome in ("ADOTA_SOMENTE_LEITURA","ADOTA_VERIFICAR_CLOUDINARY","ADOTA_DIAGNOSTICO_MIDIA","ADOTA_FCM"):
        monkeypatch.delenv(nome,raising=False)
    animal={"id":"lua","nome":"Lua","especie":"Gato","adotado":False}
    pagina={"itens":[animal],"proximo":None}
    vazia={"itens":[],"proximo":None}
    repo=Mock()
    repo.perfil.return_value={"tipo":"anunciante"}
    repo.listar_animais.return_value=pagina
    repo.animal.return_value=animal
    repo.listar_admin.return_value=vazia
    projeto=Mock(demo=True)
    def verificar(t):
        if t=="admin": return {"uid":"admin-sintetico","admin":True}
        if t=="tutor": return {"uid":"tutor-sintetico"}
        raise ErroAdota(401,"Token inválido.")
    projeto.verificar.side_effect=verificar
    chat=Mock()
    chat.listar.return_value=vazia
    monkeypatch.setattr("adota.main.Chat",Mock(return_value=chat))
    monkeypatch.setattr("adota.main.listar_avaliacoes",Mock(return_value=vazia))
    monkeypatch.setattr("adota.main.Firebase",Mock(side_effect=AssertionError("Firebase real proibido")))
    for dep,obj in ((repositorio,repo),(firebase,projeto),(midias,Mock())):
        monkeypatch.setitem(app.dependency_overrides,dep,factory(obj))
    tutor={"Authorization":"Bearer tutor"}
    admin={"Authorization":"Bearer admin"}
    def erro(j): return isinstance(j.get("erro"),str) and bool(j["erro"])
    return [
        ("health","/health",{},200,lambda j:j=={"status":"ok"}),
        ("catalogo","/animais",{},200,lambda j:j==pagina),
        ("detalhe","/animais/lua",{},200,lambda j:j==animal),
        ("meus_animais","/meus-animais",tutor,200,lambda j:j==pagina),
        ("conversas","/conversas",tutor,200,lambda j:j==vazia),
        ("avaliacoes","/anunciantes/tutor/avaliacoes",{},200,lambda j:j==vazia),
        ("admin_animais","/admin/animais",admin,200,lambda j:j==vazia),
        ("admin_negado","/admin/animais",tutor,403,erro),
        ("sem_token","/meus-animais",{},401,erro),
        ("filtro_invalido","/animais?categoria=Gato&anunciante=tutor",{},400,erro),
    ]

async def medir(concorrencia,total,cenarios):
    transport=httpx.ASGITransport(app=app,raise_app_exceptions=False)
    sem=asyncio.Semaphore(concorrencia)
    async with httpx.AsyncClient(transport=transport,base_url="http://adota-teste.local",trust_env=False) as c:
        async def chamar(i):
            nome,rota,headers,status,valida=cenarios[i%len(cenarios)]
            async with sem:
                inicio=perf_counter()
                try:
                    r=await asyncio.wait_for(c.get(rota,headers=headers),timeout=10)
                    ok=r.status_code==status and valida(r.json()) and r.headers.get("Cache-Control")=="no-store"
                    return (perf_counter()-inicio)*1000,nome,r.status_code,ok
                except Exception:
                    return (perf_counter()-inicio)*1000,nome,0,False
        inicio=perf_counter()
        resultados=await asyncio.gather(*(chamar(i) for i in range(total)))
        duracao=perf_counter()-inicio
    lat=sorted(x[0] for x in resultados)
    def p(v): return round(lat[math.ceil(v*len(lat))-1],2)
    erros=[x for x in resultados if not x[3]]
    return dict(concorrencia=concorrencia,requisicoes=total,erros=len(erros),p50_ms=p(.5),p95_ms=p(.95),p99_ms=p(.99),max_ms=round(lat[-1],2),req_s=round(total/duracao,2),duracao_s=round(duracao,3),status=dict(sorted(Counter(x[2] for x in resultados).items())),amostra_erros=erros[:5])

@pytest.mark.parametrize("nome,concorrencia,total,lotes",[
    ("referencia",1,50,1),("moderada",25,500,1),("alta",50,1000,1),
    ("pico",100,2000,1),("repeticao",20,400,3)
],ids=["referencia-1x50","moderada-25x500","alta-50x1000","pico-100x2000","repeticao-3x400"])
def test_carga_mista_progressiva(cenarios,nome,concorrencia,total,lotes):
    for i in range(lotes):
        resultado=asyncio.run(medir(concorrencia,total,cenarios))
        print("METRICA_CARGA "+json.dumps(dict(fase=nome,lote=i+1,**resultado),ensure_ascii=False))
        assert resultado["erros"]==0,resultado
        assert resultado["p95_ms"]<=2000,resultado
