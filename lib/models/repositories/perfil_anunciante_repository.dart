import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class PerfilAnuncianteReader {
  Future<Map<String, dynamic>?> perfilProprio(String uid);
}

abstract class AvaliacaoRepository {
  Future<List<double>> notas(String anuncianteId);
  Future<void> registrar({required String anuncianteId, required String avaliadorId, required double nota, required String comentario});
}

class PerfilAnuncianteFirebase implements PerfilAnuncianteReader {
  @override
  Future<Map<String, dynamic>?> perfilProprio(String uid) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return null;
    final doc = await FirebaseFirestore.instance.collection('usuarios').doc(uid).get();
    return doc.data();
  }
}

class AvaliacaoFirebaseRepository implements AvaliacaoRepository {
  @override
  Future<List<double>> notas(String anuncianteId) async {
    final snapshot = await FirebaseFirestore.instance.collection('avaliacoes')
        .where('anuncianteId', isEqualTo: anuncianteId).get();
    return snapshot.docs.map<double>((doc) => (doc.data()['nota'] ?? 0).toDouble()).toList();
  }

  @override
  Future<void> registrar({required String anuncianteId, required String avaliadorId, required double nota, required String comentario}) async {
    await FirebaseFirestore.instance.collection('avaliacoes').add({
      'anuncianteId': anuncianteId,
      'avaliadorId': avaliadorId,
      'nota': nota,
      'comentario': comentario,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }
}
