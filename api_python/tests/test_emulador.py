import base64
import io
import os
from uuid import uuid4

import httpx
import pytest
from fastapi.testclient import TestClient
from firebase_admin import auth
from PIL import Image

from adota.main import app, firebase

pytestmark = pytest.mark.skipif(os.environ.get("ADOTA_INTEGRACAO") != "1", reason="Exige emuladores Firebase locais.")


def entrar(perfil, admin=False):
    projeto = firebase()
    assert projeto.demo
    senha = "apenas-no-emulador-2026!"
    conta = auth.create_user(email=f"{uuid4().hex}@example.test", password=senha, app=projeto.app)
    if admin:
        auth.set_custom_user_claims(conta.uid, {"admin": True}, app=projeto.app)
    projeto.db.collection("usuarios").document(conta.uid).set(perfil)
    host = os.environ["FIREBASE_AUTH_EMULATOR_HOST"]
    resposta = httpx.post(
        f"http://{host}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword",
        params={"key": "fake-api-key"},
        json={"email": conta.email, "password": senha, "returnSecureToken": True},
    )
    resposta.raise_for_status()
    return conta.uid, {"Authorization": "Bearer " + resposta.json()["idToken"]}


def test_fluxo_api_fotos_adocao_moderacao_e_exclusao(tmp_path, monkeypatch):
    projeto = firebase()
    assert projeto.demo
    monkeypatch.setenv("ADOTA_MEDIA_DEMO", str(tmp_path))
    tutor, cabecalho = entrar({"nome": "Tutor", "tipo": "anunciante", "telefone": "87912345678"})
    _, outro = entrar({"nome": "Outro tutor", "tipo": "anunciante"})
    _, admin = entrar({"nome": "Admin", "tipo": "adotante"}, admin=True)
    animal = uuid4().hex
    foto = io.BytesIO()
    Image.new("RGB", (20, 20), "red").save(foto, format="JPEG")

    with TestClient(app, raise_server_exceptions=False) as cliente:
        upload = cliente.post("/fotos", params={"animal": animal}, headers=cabecalho, content=foto.getvalue())
        assert upload.status_code == 200, upload.text
        midia = upload.json()
        dados = {"id": animal, "nome": "Lua", "especie": "Gato", "fotoUrl": midia["url"], "fotos": [midia["url"]]}
        assert cliente.post("/animais", headers=outro, json=dados).status_code == 400
        resposta = cliente.post("/animais", headers=cabecalho, json=dados)
        assert resposta.status_code == 200, resposta.text
        assert projeto.db.collection("animais").document(animal).get().get("notificacaoViaApi") is True
        assert cliente.get("/animais", params={"anunciante": tutor}).json()["itens"][0]["id"] == animal
        assert cliente.get(f"/midias/{midia['id']}").status_code == 200
        assert cliente.delete(f"/fotos/{midia['id']}", headers=cabecalho).status_code == 409
        assert cliente.get(f"/animais/{animal}/contato", headers=outro).json()["telefone"] == "5587912345678"
        assert cliente.patch(f"/animais/{animal}/adocao", headers=outro, json={"adotado": True}).status_code == 403
        assert cliente.patch(f"/animais/{animal}/adocao", headers=cabecalho, json={"adotado": True}).status_code == 200
        assert cliente.get(f"/animais/{animal}/contato", headers=outro).status_code == 404
        assert cliente.get(f"/animais/{animal}").status_code == 404
        for filtro in ({}, {"categoria": "Gato"}, {"anunciante": tutor}):
            resposta_publica = cliente.get("/animais", params=filtro)
            assert resposta_publica.status_code == 200, resposta_publica.text
            assert animal not in [p["id"] for p in resposta_publica.json()["itens"]]
        meus = cliente.get("/meus-animais", headers=cabecalho)
        assert meus.status_code == 200, meus.text
        assert any(p["id"] == animal and p["adotado"] is True for p in meus.json()["itens"])
        assert animal not in [p["id"] for p in cliente.get("/meus-animais", headers=outro).json()["itens"]]
        assert cliente.get("/meus-animais").status_code == 401
        registros = cliente.get("/admin/animais", headers=admin).json()["itens"]
        assert any(p["id"] == animal and p["adotado"] is True for p in registros)
        assert cliente.patch(f"/animais/{animal}/adocao", headers=cabecalho, json={"adotado": False}).status_code == 200
        assert cliente.get(f"/animais/{animal}").status_code == 200
        resposta = cliente.get("/dashboard/resumo", headers=admin)
        assert resposta.status_code == 200, resposta.text
        registro = projeto.db.collection("animais").document(animal).get().get("historicoAdocaoApiId")
        transicao = projeto.db.collection("historicoAdocoes").document(registro).get()
        assert transicao.get("acao") == "reabertura"
        transicoes = resposta.json()["transicoes"][-1]
        assert transicoes["adocoes"] >= 1 and transicoes["reaberturas"] >= 1
        assert cliente.get("/admin/usuarios", headers=admin).status_code == 200
        assert cliente.post(f"/admin/usuarios/{tutor}/bloquear", headers=admin, json={"motivo": "Teste de moderação"}).status_code == 200
        assert cliente.get(f"/animais/{animal}/contato", headers=cabecalho).status_code in (401, 403)
        assert cliente.post(f"/admin/usuarios/{tutor}/desbloquear", headers=admin, json={"motivo": "Teste de liberação"}).status_code == 200
        assert cliente.post(f"/admin/animais/{animal}/arquivar", headers=admin, json={"motivo": "Teste de moderação"}).status_code == 200

        uid_exclusao, sessao = entrar({
            "nome": "Conta de teste", "tipo": "anunciante",
            "fotoBase64": base64.b64encode(foto.getvalue()).decode(),
        })
        assert cliente.post("/fotos", content=foto.getvalue(), headers=sessao).status_code == 422
        upload = cliente.post("/fotos", params={"animal": uuid4().hex},
                              content=foto.getvalue(), headers=sessao)
        assert upload.status_code == 200, upload.text
        apagou = cliente.post("/contas/excluir", headers=sessao)
        assert apagou.status_code == 200, apagou.text
        assert not projeto.db.collection("usuarios").document(uid_exclusao).get().exists
        assert cliente.get(f"/midias/{upload.json()['id']}").status_code == 404

def test_recuperacao_senha_auth_emulado():
    projeto = firebase()
    assert projeto.demo
    email = f"{uuid4().hex}@example.test"
    antiga = "senha-antiga-2026!"
    nova = "senha-nova-2026!"
    conta = auth.create_user(email=email, password=antiga, app=projeto.app)
    host = os.environ["FIREBASE_AUTH_EMULATOR_HOST"]
    origem = f"http://{host}"
    api = f"{origem}/identitytoolkit.googleapis.com/v1/accounts"
    chave = {"key": "fake-api-key"}
    try:
        solicitacao = httpx.post(
            f"{api}:sendOobCode", params=chave,
            json={"requestType": "PASSWORD_RESET", "email": email},
        )
        solicitacao.raise_for_status()
        codigos = httpx.get(f"{origem}/emulator/v1/projects/{projeto.projeto}/oobCodes")
        codigos.raise_for_status()
        codigo = next(c["oobCode"] for c in codigos.json()["oobCodes"]
                      if c["email"] == email and c["requestType"] == "PASSWORD_RESET")
        alteracao = httpx.post(f"{api}:resetPassword", params=chave,
                               json={"oobCode": codigo, "newPassword": nova})
        alteracao.raise_for_status()
        def login(senha):
            return httpx.post(f"{api}:signInWithPassword", params=chave,
                              json={"email": email, "password": senha, "returnSecureToken": True})
        assert login(antiga).status_code == 400
        assert login(nova).status_code == 200
        assert httpx.post(f"{api}:resetPassword", params=chave,
                          json={"oobCode": codigo, "newPassword": antiga}).status_code == 400
    finally:
        auth.delete_user(conta.uid, app=projeto.app)


def test_migracao_cloudinary_preserva_base64_e_registra_midia(monkeypatch):
    import hashlib
    from adota.migrar_cloudinary import copiar, plano
    projeto = firebase()
    assert projeto.demo
    uid, _ = entrar({"nome": "Tutor sintético", "tipo": "anunciante"})
    ref = projeto.db.collection("animais").document(uuid4().hex)
    imagem = io.BytesIO()
    Image.new("RGB", (16, 16), "blue").save(imagem, format="PNG")
    original = imagem.getvalue()
    b64 = base64.b64encode(original).decode()
    ref.set({"nome": "Animal sintético", "anuncianteId": uid, "fotoBase64": b64})
    urls = []

    def upload(arquivo, **opcoes):
        assert arquivo.read() == original
        assert opcoes["overwrite"] is False
        url = "https://res.cloudinary.com/demo/image/upload/" + opcoes["public_id"] + ".png"
        urls.append(url)
        return {"secure_url": url}

    def conferir(url, bytes_originais):
        assert url in urls and bytes_originais == original

    monkeypatch.setattr("cloudinary.uploader.upload", upload)
    monkeypatch.setattr("adota.migrar_cloudinary.conferir_url", conferir)
    snapshot = ref.get()
    copiar(snapshot, projeto.db, plano(snapshot.to_dict()))
    depois = ref.get().to_dict()
    assert depois["fotoBase64"] == b64
    assert depois["fotoUrl"] == urls[0] and depois["fotos"] == urls
    resposta = TestClient(app).get(f"/animais/{ref.id}")
    assert resposta.status_code == 200
    assert resposta.json()["fotoUrl"] == urls[0] and "fotoBase64" not in resposta.json()
    identificador = hashlib.sha256(f"{ref.id}:{uid}:{hashlib.sha256(original).hexdigest()}".encode()).hexdigest()[:32]
    midia = projeto.db.collection("midiasApi").document(identificador).get().to_dict()
    assert midia["uid"] == uid and midia["animal"] == ref.id
    assert midia["estado"] == "pronto" and midia["sha256"] == hashlib.sha256(original).hexdigest()
    with pytest.raises(ValueError, match="Documento alterado"):
        copiar(snapshot, projeto.db, [original])
    assert ref.get().to_dict() == depois


def test_cadastro_alteracao_de_senha_e_email_verificado():
    projeto = firebase()
    assert projeto.demo
    host = os.environ["FIREBASE_AUTH_EMULATOR_HOST"]
    origem = f"http://{host}"
    contas = f"{origem}/identitytoolkit.googleapis.com/v1/accounts"
    codigos = f"{origem}/emulator/v1/projects/{projeto.projeto}/oobCodes"
    nonce = uuid4().hex
    atual = f"antes-{nonce}@example.test"
    novo = f"depois-{nonce}@example.test"
    senha_inicial = "credencial-inicial-de-teste"
    senha_nova = "credencial-alterada-de-teste"

    with httpx.Client(params={"key": "fake-api-key"}, timeout=5) as cliente:
        def login(email, senha):
            return cliente.post(f"{contas}:signInWithPassword", json={
                "email": email, "password": senha, "returnSecureToken": True,
            })

        cadastro = cliente.post(f"{contas}:signUp", json={
            "email": atual, "password": senha_inicial, "returnSecureToken": True,
        })
        cadastro.raise_for_status()
        uid = cadastro.json()["localId"]
        try:
            sessao = login(atual, senha_inicial)
            sessao.raise_for_status()
            troca = cliente.post(f"{contas}:update", json={
                "idToken": sessao.json()["idToken"], "password": senha_nova,
                "returnSecureToken": True,
            })
            troca.raise_for_status()
            assert login(atual, senha_inicial).status_code == 400
            sessao = login(atual, senha_nova)
            sessao.raise_for_status()

            anteriores = cliente.get(codigos)
            anteriores.raise_for_status()
            ids = {codigo["oobCode"] for codigo in anteriores.json()["oobCodes"]}
            solicitacao = cliente.post(f"{contas}:sendOobCode", json={
                "requestType": "VERIFY_AND_CHANGE_EMAIL",
                "idToken": sessao.json()["idToken"], "newEmail": novo,
            })
            solicitacao.raise_for_status()
            assert auth.get_user(uid, app=projeto.app).email == atual
            resposta = cliente.get(codigos)
            resposta.raise_for_status()
            codigo = next(codigo["oobCode"] for codigo in resposta.json()["oobCodes"]
                          if codigo["requestType"] == "VERIFY_AND_CHANGE_EMAIL"
                          and codigo["oobCode"] not in ids)
            cliente.post(f"{contas}:update", json={"oobCode": codigo}).raise_for_status()
            conta = auth.get_user(uid, app=projeto.app)
            assert conta.email == novo and conta.email_verified
            assert login(atual, senha_nova).status_code == 400
            sessao = login(novo, senha_nova)
            assert sessao.status_code == 200 and sessao.json()["localId"] == uid
        finally:
            auth.delete_user(uid, app=projeto.app)


def test_chat_privado_cifrado_e_exclusao(monkeypatch):
    projeto = firebase()
    monkeypatch.setenv("ADOTA_CHAT_KEY_V1", base64.b64encode(os.urandom(32)).decode())
    tutor, h_tutor = entrar({"nome": "Tutor", "tipo": "anunciante"})
    adotante, h_adotante = entrar({"nome": "Adotante", "tipo": "adotante"})
    _, terceiro = entrar({"nome": "Terceiro", "tipo": "adotante"}, admin=True)
    pet = uuid4().hex
    projeto.db.collection("animais").document(pet).set({"nome": "Lua", "anuncianteId": tutor, "adotado": False})
    with TestClient(app, raise_server_exceptions=False) as cliente:
        rota = "/conversas"
        assert cliente.post(rota, json={"petId": pet}).status_code == 401
        assert cliente.post(rota, json={"petId": pet}, headers=h_tutor).status_code == 400
        resposta = cliente.post(rota, json={"petId": pet}, headers=h_adotante)
        assert resposta.status_code == 200, resposta.text
        conversa = resposta.json()["id"]
        assert cliente.post(rota, json={"petId": pet}, headers=h_adotante).json()["id"] == conversa
        msg = rota + "/" + conversa + "/mensagens"
        dados = {"id": uuid4().hex, "texto": "Gostaria de adotar a Lua!"}
        assert cliente.post(msg, json=dados, headers=h_adotante).status_code == 200
        assert cliente.post(msg, json=dados, headers=h_adotante).status_code == 200
        assert cliente.get(msg, headers=terceiro).status_code == 404
        assert cliente.post(msg, json=dados, headers=terceiro).status_code == 404
        recebidas = cliente.get(msg, headers=h_tutor).json()["itens"]
        assert len(recebidas) == 1 and recebidas[0]["texto"] == dados["texto"] and not recebidas[0]["minha"]
        resposta_tutor = {"id": uuid4().hex, "texto": "Vamos conversar!"}
        assert cliente.post(msg, json=resposta_tutor, headers=h_tutor).status_code == 200
        novas = cliente.get(msg, params={"depois": dados["id"]}, headers=h_adotante).json()["itens"]
        assert len(novas) == 1 and novas[0]["texto"] == resposta_tutor["texto"] and not novas[0]["minha"]
        ref = projeto.db.collection("conversasAdocao").document(conversa)
        assert (ref.get().get("revisarApos") - ref.get().get("atualizadoEm")).days >= 364
        persistido = ref.collection("mensagensAdocao").document(dados["id"]).get().to_dict()
        assert "texto" not in persistido and dados["texto"] not in str(persistido)
        assert conversa in [c["id"] for c in cliente.get(rota, headers=h_tutor).json()["itens"]]
        assert conversa not in [c["id"] for c in cliente.get(rota, headers=terceiro).json()["itens"]]
        assert cliente.post("/contas/excluir", headers=h_adotante).status_code == 200
        assert not ref.get().exists and not ref.collection("mensagensAdocao").document(dados["id"]).get().exists


def test_contrato_catalogo_firestore_api_com_paginacao():
    from datetime import datetime, timezone

    projeto = firebase()
    assert projeto.demo
    tutor, h_tutor = entrar({"nome": "Tutor contrato", "tipo": "anunciante"})
    outro, h_outro = entrar({"nome": "Outro contrato", "tipo": "anunciante"})
    colecao = projeto.db.collection("animais")
    prefixo = uuid4().hex
    publicos = [f"{prefixo}{i:02d}" for i in range(27)]
    adotado = f"{prefixo}adotado"
    alheio = f"{prefixo}alheio"
    ids = publicos + [adotado, alheio]
    batch = projeto.db.batch()
    for id_animal in ids:
        batch.set(colecao.document(id_animal), {
            "nome": "Animal sintético", "especie": "Gato",
            "anuncianteId": outro if id_animal == alheio else tutor,
            "adotado": id_animal == adotado,
            "criadoEm": datetime(2026, 1, 1, tzinfo=timezone.utc),
        })
    batch.commit()
    host = os.environ["FIRESTORE_EMULATOR_HOST"]
    raiz = f"projects/{projeto.projeto}/databases/(default)/documents"
    url = f"http://{host}/v1/{raiz}:runQuery"

    def consultar_firestore(proprios=False, cursor=None, headers=None):
        filtros = [{"fieldFilter": {
            "field": {"fieldPath": "anuncianteId"}, "op": "EQUAL",
            "value": {"stringValue": tutor},
        }}]
        if not proprios:
            filtros.append({"fieldFilter": {
                "field": {"fieldPath": "adotado"}, "op": "EQUAL",
                "value": {"booleanValue": False},
            }})
        consulta = {
            "from": [{"collectionId": "animais"}],
            "where": filtros[0] if proprios else {
                "compositeFilter": {"op": "AND", "filters": filtros}},
        }
        if not proprios:
            consulta.update({
                "orderBy": [{"field": {"fieldPath": "__name__"}, "direction": "ASCENDING"}],
                "limit": 26,
            })
            if cursor:
                consulta["startAt"] = {"before": False, "values": [
                    {"referenceValue": f"{raiz}/animais/{cursor}"}]}
        return httpx.post(url, headers=headers or {}, json={"structuredQuery": consulta}, timeout=10)

    def ids_firestore(resposta):
        assert resposta.status_code == 200, resposta.text
        return [item["document"]["name"].rsplit("/", 1)[-1]
                for item in resposta.json() if "document" in item]

    try:
        with TestClient(app, raise_server_exceptions=False) as cliente:
            primeira = cliente.get("/animais", params={"anunciante": tutor})
            assert primeira.status_code == 200, primeira.text
            pagina = primeira.json()
            fs_primeira = ids_firestore(consultar_firestore(headers=h_outro))
            assert len(fs_primeira) == 26
            assert [p["id"] for p in pagina["itens"]] == fs_primeira[:25] == publicos[:25]
            assert pagina["proximo"] == fs_primeira[24]
            segunda = cliente.get("/animais", params={"anunciante": tutor, "cursor": pagina["proximo"]})
            assert segunda.status_code == 200, segunda.text
            fs_segunda = ids_firestore(consultar_firestore(cursor=pagina["proximo"], headers=h_outro))
            assert [p["id"] for p in segunda.json()["itens"]] == fs_segunda == publicos[25:]
            assert segunda.json()["proximo"] is None
            assert cliente.get("/animais", params={"anunciante": tutor, "cursor": alheio}).status_code == 400

            fs_proprios = ids_firestore(consultar_firestore(proprios=True, headers=h_tutor))
            meus_ids = []
            cursor = None
            for _ in range(3):
                meus = cliente.get("/meus-animais", headers=h_tutor,
                                   params={"cursor": cursor} if cursor else {})
                assert meus.status_code == 200, meus.text
                meus_ids.extend(p["id"] for p in meus.json()["itens"])
                cursor = meus.json()["proximo"]
                if cursor is None:
                    break
            assert cursor is None
            assert sorted(meus_ids) == sorted(fs_proprios) == sorted(publicos + [adotado])
            assert consultar_firestore(proprios=True, headers=h_outro).status_code == 403
            assert consultar_firestore(proprios=True).status_code in (401, 403)
            assert cliente.get("/meus-animais").status_code == 401
            outros = cliente.get("/meus-animais", headers=h_outro)
            assert outros.status_code == 200, outros.text
            assert [p["id"] for p in outros.json()["itens"]] == [alheio]
            assert cliente.get(f"/animais/{adotado}").status_code == 404
    finally:
        limpeza = projeto.db.batch()
        for id_animal in ids:
            limpeza.delete(colecao.document(id_animal))
        limpeza.delete(projeto.db.collection("usuarios").document(tutor))
        limpeza.delete(projeto.db.collection("usuarios").document(outro))
        limpeza.commit()
        auth.delete_user(tutor, app=projeto.app)
        auth.delete_user(outro, app=projeto.app)


def test_gestao_assistida_cadastro_edicao_auditoria_e_permissoes():
    projeto = firebase()
    assert projeto.demo
    operador, admin = entrar({"nome": "Admin sintético", "tipo": "adotante"}, admin=True)
    comum, sessao = entrar({"nome": "Conta sintética", "tipo": "adotante"})
    email = f"assistido-{uuid4().hex}@example.test"
    perfil = {"nome": "Tutor sintético", "telefone": "87999990000",
              "cidade": "Garanhuns", "estado": "PE", "tipo": "anunciante",
              "tipoAnunciante": "Protetor Independente"}
    pet = uuid4().hex
    motivo = "Cadastro assistido de teste"
    with TestClient(app, raise_server_exceptions=False) as cliente:
        corpo = {"email": email, "perfil": perfil, "motivo": motivo, "autorizado": True}
        assert cliente.post("/admin/usuarios/cadastrar", headers=sessao, json=corpo).status_code == 403
        resposta = cliente.post("/admin/usuarios/cadastrar", headers=admin, json=corpo)
        assert resposta.status_code == 200, resposta.text
        uid = resposta.json()["id"]
        assert auth.get_user(uid, app=projeto.app).email == email
        assert not auth.get_user(uid, app=projeto.app).custom_claims
        assert cliente.post("/admin/usuarios/cadastrar", headers=admin, json=corpo).status_code == 409
        cadastro = {"id": pet, "tutor": uid, "animal": {"nome": "Lua", "especie": "Gato"},
                    "motivo": motivo, "autorizado": True}
        assert cliente.post("/admin/animais/cadastrar", headers=sessao, json=cadastro).status_code == 403
        criado = cliente.post("/admin/animais/cadastrar", headers=admin, json=cadastro)
        assert criado.status_code == 200, criado.text
        ref = projeto.db.collection("animais").document(pet)
        assert ref.get().get("anuncianteId") == uid
        assert cliente.get(f"/admin/usuarios/{uid}/perfil", headers=admin).status_code == 200
        assert cliente.get(f"/admin/usuarios/{operador}/perfil", headers=admin).status_code == 403
        editado = cliente.patch(f"/admin/usuarios/{uid}/perfil", headers=admin,
                                 json={"perfil": {**perfil, "nome": "Tutor corrigido"}, "motivo": motivo})
        assert editado.status_code == 200, editado.text
        assert ref.get().get("usuarioNome") == "Tutor corrigido"
        antes = ref.get().to_dict()
        edicao = cliente.put(f"/admin/animais/{pet}/editar", headers=admin,
                             json={"animal": {"nome": "Lua corrigida", "especie": "Gato"}, "motivo": motivo})
        assert edicao.status_code == 200, edicao.text
        depois = ref.get().to_dict()
        assert depois["nome"] == "Lua corrigida"
        for campo in ("anuncianteId", "adotado", "criadoEm", "fotos", "fotoUrl"):
            assert depois.get(campo) == antes.get(campo)
        assert cliente.get(f"/admin/animais/{pet}/detalhes", headers=admin).status_code == 200
        auditoria = list(projeto.db.collection("auditoriaAdmin").where("adminId", "==", operador).stream())
        assert {"cadastrar_usuario", "cadastrar_animal", "editar_perfil", "editar_animal"} <= {d.get("acao") for d in auditoria}


def test_avaliacoes_publicas_e_denuncias_bilaterais(monkeypatch):
    projeto = firebase()
    assert projeto.demo
    monkeypatch.setenv("ADOTA_CHAT_KEY_V1", base64.b64encode(os.urandom(32)).decode())
    tutor, ht = entrar({"nome": "Tutor teste", "tipo": "anunciante"})
    adotante, ha = entrar({"nome": "Adotante teste", "tipo": "adotante"})
    terceiro, hx = entrar({"nome": "Terceiro teste", "tipo": "adotante"}, admin=True)
    pet = uuid4().hex
    db = projeto.db
    db.collection("animais").document(pet).set({"nome": "Pet teste", "anuncianteId": tutor, "adotado": False})
    prefixo = uuid4().hex
    for i in range(21):
        db.collection("avaliacoes").document(f"{prefixo}{i:02d}").set({
            "anuncianteId": tutor, "avaliadorId": adotante, "nota": 4,
            "comentario": f"Comentário {i}", "campoPrivado": "não publicar"})
    with TestClient(app, raise_server_exceptions=False) as cliente:
        r = cliente.get(f"/anunciantes/{tutor}/avaliacoes")
        assert r.status_code == 200, r.text
        dados = r.json()
        assert len(dados["itens"]) == 20 and dados["proximo"]
        assert all(set(x) == {"id", "nota", "comentario", "criadoEm"} for x in dados["itens"])
        pagina = cliente.get(f"/anunciantes/{tutor}/avaliacoes", params={"cursor": dados["proximo"]})
        assert pagina.status_code == 200, pagina.text
        assert len(pagina.json()["itens"]) == 1 and pagina.json()["proximo"] is None
        assert cliente.get(f"/anunciantes/{adotante}/avaliacoes", params={"cursor": dados["proximo"]}).status_code == 400
        abertura = cliente.post("/conversas", headers=ha, json={"petId": pet})
        assert abertura.status_code == 200, abertura.text
        conversa = abertura.json()["id"]
        rota = f"/conversas/{conversa}/denunciar"
        assert cliente.post(rota, json={"motivo": "Teste denúncia"}).status_code == 401
        assert cliente.post(rota, headers=hx, json={"motivo": "Teste denúncia"}).status_code == 404
        assert cliente.post(rota, headers=ht, json={"motivo": "abc"}).status_code == 422
        assert cliente.post(rota, headers=ht, json={"motivo": "Teste denúncia", "usuarioDenunciadoId": terceiro}).status_code == 422
        for sessao in (ht, ha):
            resultado = cliente.post(rota, headers=sessao, json={"motivo": "Teste denúncia"})
            assert resultado.status_code == 200, resultado.text
            assert cliente.post(rota, headers=sessao, json={"motivo": "Teste denúncia"}).status_code == 409
        registros = cliente.get("/admin/denuncias", headers=hx)
        assert registros.status_code == 200, registros.text
        itens = [x for x in registros.json()["itens"] if x.get("animalId") == pet]
        assert {x["usuarioDenunciadoId"] for x in itens} == {tutor, adotante}
        assert {x["perfilDenunciado"] for x in itens} == {"anunciante", "adotante"}
        assert all("texto" not in x and "conversaId" not in x and "autorId" not in x for x in itens)
        assert cliente.get(f"/conversas/{conversa}/mensagens", headers=hx).status_code == 404
        assert cliente.post(f"/admin/denuncias/{itens[0]['id']}/resolver", headers=hx,
                            json={"motivo": "Análise teste"}).status_code == 200
