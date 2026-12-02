import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class FotosEnviadas {
  final List<Reference> referencias;
  final List<String> urls;
  FotosEnviadas(this.referencias, this.urls);

  Future<void> limpar() async {
    for (final ref in referencias) {
      try { await ref.delete(); } catch (_) {}
    }
  }
}

class ArmazenamentoFotosService {
  static const limiteBytes = 5 * 1024 * 1024;

  Future<FotosEnviadas> salvar({required String uid, required String pasta, required List<Uint8List> fotos}) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('Sessão inválida.');
    if (fotos.isEmpty || fotos.length > 5 || fotos.any((b) => b.isEmpty || b.length > limiteBytes)) {
      throw ArgumentError('Tamanho ou quantidade de fotos inválido.');
    }
    final enviados = FotosEnviadas([], []);
    final lote = DateTime.now().microsecondsSinceEpoch;
    try {
      for (var i = 0; i < fotos.length; i++) {
        final ref = FirebaseStorage.instance.ref('$pasta/${lote}_$i.jpg');
        enviados.referencias.add(ref);
        await ref.putData(fotos[i], SettableMetadata(contentType: 'image/jpeg'));
        enviados.urls.add(await ref.getDownloadURL());
      }
      return enviados;
    } catch (_) {
      await enviados.limpar();
      rethrow;
    }
  }
}
