import 'package:adota_facil/models/pet_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class AnimalReader {
  Future<List<PetModel>> buscarAnimais();
  Future<List<PetModel>> buscarPorCategoria(String categoria);
  Future<PetModel> buscarPorId(String id);
}

abstract class AnunciosPropriosReader {
  Future<List<PetModel>> buscarPorAnunciante(String anuncianteId);
}

abstract class AnunciosPublicosReader {
  Future<PaginaAnimais> buscarPublicosPorAnunciante(String anuncianteId, {Object? cursor});
}

void exigirTitularDosAnuncios(String anuncianteId, String? uidAtual) {
  if (anuncianteId.isEmpty || uidAtual != anuncianteId) {
    throw StateError('Sessão inválida.');
  }
}

List<PetModel> filtrarAnunciosDoTutor(Iterable<PetModel> animais, String anuncianteId, {required bool incluirAdotados}) =>
    animais.where((pet) => pet.anuncianteId == anuncianteId && (incluirAdotados || !pet.adotado)).toList();

abstract class AnimalWriter {
  Future<void> cadastrarAnimal(PetModel animal);
  Future<void> atualizarAnimal(PetModel animal);
  Future<void> marcarComoAdotado(String id, bool adotado);
  Future<void> excluirAnimal(String id);
  String gerarNovoId();
}

abstract class AnimalRepository implements AnimalReader, AnimalWriter, AnunciosPropriosReader {}

class PaginaAnimais {
  final List<PetModel> animais;
  final Object? cursor;
  final bool temMais;
  const PaginaAnimais(this.animais, this.cursor, this.temMais);
}

abstract class AnimalPaginadoRepository {
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor});
}

class AnimalRepositoryImpl implements AnimalRepository, AnimalPaginadoRepository, AnunciosPublicosReader {
  final FirebaseFirestore _firestore;
  final String? Function() _uidAtual;
  static const String _colecao = 'animais';

  AnimalRepositoryImpl({FirebaseFirestore? firestore, String? Function()? uidAtual})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _uidAtual = uidAtual ?? (() => FirebaseAuth.instance.currentUser?.uid);

  @override
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor}) async {
    Query<Map<String, dynamic>> consulta = _firestore.collection(_colecao).where('adotado', isEqualTo: false);
    if (categoria != null) consulta = consulta.where('especie', isEqualTo: categoria);
    consulta = consulta.orderBy('criadoEm', descending: true);
    if (cursor != null && cursor is! DocumentSnapshot<Map<String,dynamic>>) throw ArgumentError('Cursor incompatível.');
    if (cursor is DocumentSnapshot<Map<String,dynamic>>) {
      if (categoria != null && cursor.data()?['especie'] != categoria) throw ArgumentError('Cursor incompatível.');
      consulta = consulta.startAfterDocument(cursor);
    }
    final snapshot = await consulta.limit(26).get();
    final docs = snapshot.docs.take(25).toList();
    return PaginaAnimais(docs.map((d)=>PetModel.fromFirestore(d.data(),d.id)).toList(),
      snapshot.docs.length > 25 ? docs.last : null, snapshot.docs.length > 25);
  }

  @override
  Future<PaginaAnimais> buscarPublicosPorAnunciante(String anuncianteId, {Object? cursor}) async {
    if (anuncianteId.isEmpty) throw ArgumentError('Anunciante inválido.');
    if (cursor != null && cursor is! DocumentSnapshot<Map<String, dynamic>>) throw ArgumentError('Cursor incompatível.');
    Query<Map<String, dynamic>> consulta = _firestore.collection(_colecao)
        .where('anuncianteId', isEqualTo: anuncianteId)
        .where('adotado', isEqualTo: false).orderBy(FieldPath.documentId);
    if (cursor is DocumentSnapshot<Map<String, dynamic>>) {
      if (cursor.data()?['anuncianteId'] != anuncianteId) throw ArgumentError('Cursor incompatível.');
      consulta = consulta.startAfterDocument(cursor);
    }
    final snapshot = await consulta.limit(26).get();
    final docs = snapshot.docs.take(25).toList();
    final animais = filtrarAnunciosDoTutor(docs.map((d) => PetModel.fromFirestore(d.data(), d.id)), anuncianteId, incluirAdotados: false);
    return PaginaAnimais(animais, snapshot.docs.length > 25 ? docs.last : null, snapshot.docs.length > 25);
  }

  @override
  Future<List<PetModel>> buscarAnimais() async {
    final snapshot = await _firestore
        .collection(_colecao)
        .where('adotado', isEqualTo: false)
        .orderBy('criadoEm', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => PetModel.fromFirestore(doc.data(), doc.id))
        .toList();
  }

  @override
  Future<List<PetModel>> buscarPorCategoria(String categoria) async {
    final snapshot = await _firestore
        .collection(_colecao)
        .where('especie', isEqualTo: categoria)
        .where('adotado', isEqualTo: false)
        .orderBy('criadoEm', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => PetModel.fromFirestore(doc.data(), doc.id))
        .toList();
  }

  @override
  Future<PetModel> buscarPorId(String id) async {
    try {
      final doc = await _firestore.collection(_colecao).doc(id).get();
      if (!doc.exists || doc.data()?['adotado'] == true) {
        throw StateError('Animal não encontrado.');
      }
      return PetModel.fromFirestore(doc.data()!, doc.id);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'not-found') {
        throw StateError('Animal não encontrado.');
      }
      rethrow;
    }
  }

  @override
  Future<List<PetModel>> buscarPorAnunciante(String anuncianteId) async {
    exigirTitularDosAnuncios(anuncianteId, _uidAtual());
    // Sem orderBy aqui de propósito: where + orderBy em campos diferentes
    // exige um índice composto no Firestore. Pra lista de um único
    // anunciante (tipicamente pequena), ordenar em Dart depois de buscar
    // evita essa dependência sem custo perceptível.
    final snapshot = await _firestore
        .collection(_colecao)
        .where('anuncianteId', isEqualTo: anuncianteId)
        .get();

    final pets = filtrarAnunciosDoTutor(snapshot.docs.map((doc) => PetModel.fromFirestore(doc.data(), doc.id)), anuncianteId, incluirAdotados: true);

    pets.sort((a, b) {
      final dataA = a.criadoEm;
      final dataB = b.criadoEm;
      if (dataA == null && dataB == null) return 0;
      if (dataA == null) return 1;
      if (dataB == null) return -1;
      return dataB.compareTo(dataA);
    });

    return pets;
  }

  @override
  Future<void> cadastrarAnimal(PetModel animal) async {
    final id = animal.id.isNotEmpty ? animal.id : gerarNovoId();
    await _firestore
        .collection(_colecao)
        .doc(id)
        .set(animal.copyWith(id: id).toFirestore(), SetOptions(merge: true));
  }

  @override
  Future<void> atualizarAnimal(PetModel animal) async {
    if (animal.id.isEmpty) throw ArgumentError('O animal precisa de um id.');
    await _firestore
        .collection(_colecao)
        .doc(animal.id)
        .update(animal.toFirestore()..remove('adotado')..remove('criadoEm'));
  }

  @override
  Future<void> marcarComoAdotado(String id, bool adotado) async {
    final ref = _firestore.collection(_colecao).doc(id);
    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(ref);
      if (!doc.exists) throw StateError('Animal não encontrado.');
      if ((doc.data()?['adotado'] == true) == adotado) return;
      transaction.update(ref, {
        'adotado': adotado,
        'adotadoEm': adotado ? FieldValue.serverTimestamp() : FieldValue.delete(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> excluirAnimal(String id) async {
    final ativo = _firestore.collection(_colecao).doc(id);
    final arquivo = _firestore.collection('animaisArquivados').doc(id);
    await _firestore.runTransaction((t) async {
      final doc = await t.get(ativo);
      if (!doc.exists) throw StateError('Animal não encontrado.');
      t.set(arquivo, {...doc.data()!, 'arquivadoEm': FieldValue.serverTimestamp()});
      t.delete(ativo);
    });
  }

  @override
  String gerarNovoId() {
    return _firestore.collection(_colecao).doc().id;
  }
}