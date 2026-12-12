import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class FotoPerfilWriter {
  Future<void> salvarFoto(String uid, Uint8List bytes);
}

class EdicaoPerfilRepository implements FotoPerfilWriter {
  Future<void> salvar({required String uid, required String nome, required String telefone, required String estado, required String cidade, required String tipo, String? tipoAnunciante}) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('Sessão inválida.');
    if (nome.trim().isEmpty || !['adotante', 'anunciante', 'ambos'].contains(tipo)) throw ArgumentError('Dados inválidos.');
    await FirebaseFirestore.instance.collection('usuarios').doc(uid).update({
      'nome': nome.trim(),
      'telefone': telefone.trim(),
      'estado': estado.trim(),
      'cidade': cidade.trim(),
      'tipo': tipo,
      'tipoAnunciante': tipo == 'adotante' ? null : tipoAnunciante,
    });
  }

  static String codificarFoto(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > 600 * 1024) {
      throw ArgumentError('A foto do perfil deve ter até 600 KB.');
    }
    return base64Encode(bytes);
  }

  @override
  Future<void> salvarFoto(String uid, Uint8List bytes) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Sessão inválida.');
    }
    await FirebaseFirestore.instance.collection('usuarios').doc(uid).update({
      'fotoUrl': '',
      'fotoBase64': codificarFoto(bytes),
    });
  }

  Future<void> solicitarEmail(String email, String senha) async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null || usuario.email == null) throw StateError('Sessão inválida.');
    if (!usuario.providerData.any((p) => p.providerId == 'password')) throw StateError('A alteração de e-mail exige uma conta com senha.');
    await usuario.reauthenticateWithCredential(EmailAuthProvider.credential(email: usuario.email!, password: senha));
    await usuario.verifyBeforeUpdateEmail(email.trim());
  }

  Future<String?> sincronizarEmail(String uid) async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null || usuario.uid != uid) return null;
    await usuario.reload();
    final atualizado = FirebaseAuth.instance.currentUser;
    if (atualizado == null || atualizado.uid != uid || !atualizado.emailVerified || atualizado.email == null) return null;
    await atualizado.getIdToken(true);
    await FirebaseFirestore.instance.collection('usuarios').doc(uid).update({'email': atualizado.email});
    return atualizado.email;
  }
}
