from datetime import datetime
from google.cloud.firestore_v1 import FieldFilter
from .repositorios import validar_id
from .schemas import ErroAdota


def listar_avaliacoes(db, anunciante, cursor=None):
    anunciante = validar_id(anunciante)
    colecao = db.collection("avaliacoes")
    consulta = colecao.where(filter=FieldFilter("anuncianteId", "==", anunciante)).order_by("__name__")
    if cursor:
        anterior = colecao.document(validar_id(cursor)).get()
        if not anterior.exists or anterior.get("anuncianteId") != anunciante:
            raise ErroAdota(400, "Atualize a lista de avaliações.")
        consulta = consulta.start_after(anterior)
    docs = list(consulta.limit(21).stream())
    itens = []
    for doc in docs[:20]:
        dados = doc.to_dict()
        nota = dados.get("nota")
        if isinstance(nota, bool) or not isinstance(nota, (int, float)) or not 1 <= nota <= 5:
            continue
        data = dados.get("criadoEm")
        comentario = dados.get("comentario")
        itens.append({"id": doc.id, "nota": nota,
                      "comentario": comentario[:500] if isinstance(comentario, str) else "",
                      "criadoEm": data.isoformat() if isinstance(data, datetime) else None})
    return {"itens": itens, "proximo": docs[19].id if len(docs) > 20 else None}
