"""Carga limitada dentro do processo ASGI; nunca acessa a API publicada."""
import asyncio
import json
import math
import os
from pathlib import Path
from time import perf_counter
from unittest.mock import Mock

import httpx
import pytest

from adota.main import app, firebase, midias, repositorio


def fornecer(objeto):
    def resolver():
        return objeto
    return resolver


async def medir(concorrencia, total, cenarios):
    semaforo = asyncio.Semaphore(concorrencia)
    transport = httpx.ASGITransport(app=app, raise_app_exceptions=False)
    # ASGITransport não abre conexão HTTP externa e não aceita URL de destino do usuário.
    async with httpx.AsyncClient(transport=transport, base_url="http://adota-teste.local",
                                 trust_env=False) as cliente:
        async def requisicao(i):
            rota, headers, validar = cenarios[i % len(cenarios)]
            async with semaforo:
                inicio = perf_counter()
                try:
                    r = await asyncio.wait_for(cliente.get(rota, headers=headers), timeout=10)
                    ok = r.status_code == 200 and validar(r.json())
                    erro = None if ok else f"{rota}: HTTP {r.status_code} ou contrato inválido"
                except Exception as exc:
                    erro = f"{rota}: {type(exc).__name__}"
                return (perf_counter() - inicio) * 1000, erro

        inicio = perf_counter()
        resultados = await asyncio.gather(*(requisicao(i) for i in range(total)))
        duracao = perf_counter() - inicio
    latencias = sorted(ms for ms, _ in resultados)
    erros = [erro for _, erro in resultados if erro]

    def percentil(p):
        return round(latencias[max(0, math.ceil(len(latencias) * p) - 1)], 2)

    return {"requisicoes_simultaneas": concorrencia, "requisicoes": total,
            "erros": len(erros), "taxa_erros_pct": round(100 * len(erros) / total, 2),
            "p50_ms": percentil(.50), "p95_ms": percentil(.95),
            "p99_ms": percentil(.99), "max_ms": round(latencias[-1], 2),
            "requisicoes_por_segundo": round(total / duracao, 2),
            "duracao_segundos": round(duracao, 3), "amostra_erros": erros[:5]}


def test_carga_progressiva_com_dados_sinteticos(monkeypatch):
    animal = {"id": "lua", "nome": "Lua", "especie": "Gato", "adotado": False}
    repo = Mock()
    repo.perfil.return_value = {"tipo": "anunciante"}
    repo.listar_animais.return_value = {"itens": [animal], "proximo": None}
    repo.animal.return_value = animal
    projeto = Mock(demo=True)
    projeto.verificar.return_value = {"uid": "tutor-teste"}
    for dep, obj in ((repositorio, repo), (firebase, projeto), (midias, Mock())):
        monkeypatch.setitem(app.dependency_overrides, dep, fornecer(obj))
    monkeypatch.setattr("adota.main.Firebase", Mock(side_effect=AssertionError("Firebase real proibido")))
    cenarios = [
        ("/health", {}, lambda j: j == {"status": "ok"}),
        ("/animais", {}, lambda j: j == {"itens": [animal], "proximo": None}),
        ("/animais/lua", {}, lambda j: j == animal),
        ("/meus-animais", {"Authorization": "Bearer teste-sintetico"},
         lambda j: j == {"itens": [animal], "proximo": None}),
    ]
    fases = [asyncio.run(medir(c, n, cenarios)) for c, n in ((5, 100), (20, 300))]
    relatorio = {"ambiente": "ASGI em processo com repositório e autenticação sintéticos",
                 "limite_p95_ms": 2000, "limite_erros_pct": 0, "fases": fases}
    print(json.dumps(relatorio, ensure_ascii=False, indent=2))
    if destino := os.environ.get("ADOTA_RELATORIO_CARGA"):
        path = Path(destino)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(relatorio, ensure_ascii=False, indent=2), encoding="utf-8")
    for fase in fases:
        assert fase["erros"] == 0, fase
        assert fase["p95_ms"] <= relatorio["limite_p95_ms"], fase
    assert projeto.verificar.call_count == 100
    assert repo.listar_animais.call_count == 200


@pytest.mark.skipif(os.environ.get("ADOTA_CARGA_EMULADOR") != "1",
                    reason="Carga opcional somente no Firebase Emulator local.")
def test_carga_catalogo_emulador_local(monkeypatch):
    from datetime import datetime, timezone
    from uuid import uuid4

    assert os.environ.get("ADOTA_FIREBASE_PROJECT", "demo-adota-facil") == "demo-adota-facil"
    for nome in ("FIREBASE_AUTH_EMULATOR_HOST", "FIRESTORE_EMULATOR_HOST"):
        host = os.environ.get(nome, "")
        assert host.startswith(("127.0.0.1:", "localhost:")) and host.rsplit(":", 1)[1].isdigit(), nome
    projeto = firebase()
    assert projeto.demo and projeto.projeto == "demo-adota-facil"
    repo = repositorio()
    assert repo.db is projeto.db
    identificador = "carga-" + uuid4().hex
    refs = [repo.db.collection("animais").document(f"{identificador}-{i}") for i in range(12)]
    try:
        for i, ref in enumerate(refs):
            ref.set({"nome": f"Pet sintético {i}", "especie": "Gato", "adotado": False,
                     "anuncianteId": identificador, "criadoEm": datetime.now(timezone.utc)})
        esperados = {r.id for r in refs}
        cenarios = [(f"/animais?anunciante={identificador}", {},
                     lambda j: {a["id"] for a in j["itens"]} == esperados)]
        fase = asyncio.run(medir(8, 80, cenarios))
        print(json.dumps({"ambiente": "Firebase Emulator local", "fase": fase}, ensure_ascii=False))
        assert fase["erros"] == 0, fase
        assert fase["p95_ms"] <= 5000, fase
    finally:
        for ref in refs:
            ref.delete()
