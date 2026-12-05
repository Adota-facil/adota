import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DenunciaRepository {
  Future<void> enviar(String animalId, String motivo) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final texto = motivo.trim();
    if (uid == null) throw StateError('Entre na sua conta.');
    if (texto.length < 5 || texto.length > 500) throw ArgumentError('Descreva o motivo da denúncia.');
    await FirebaseFirestore.instance.collection('denuncias').add({
      'animalId': animalId, 'autorId': uid, 'motivo': texto,
      'status': 'pendente', 'criadoEm': FieldValue.serverTimestamp(),
    });
  }
}
