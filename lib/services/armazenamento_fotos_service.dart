import 'dart:typed_data';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class FotosEnviadas {
  final List<Future<void> Function()> _limpezas = [];
  final List<String> urls = [];

  Future<void> limpar() async {
    for (final remover in _limpezas) {
      try { await remover(); } catch (_) {}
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
    final enviados = FotosEnviadas();
    final lote = DateTime.now().microsecondsSinceEpoch;
    try {
      for (var i = 0; i < fotos.length; i++) {
        if (adotaApiPython) {
          final partes = pasta.split('/');
          final animal = partes.length == 3 && partes.first == 'pets'
              ? partes.last
              : null;
          const api = AdotaApiService();
          final resultado = await api.enviarFoto(fotos[i], animal: animal);
          final id = resultado['id'] as String;
          enviados._limpezas.add(() async {
            await api.solicitar('/fotos/$id', metodo: 'DELETE');
          });
          enviados.urls.add(resultado['url'] as String);
          continue;
        }
        final ref = FirebaseStorage.instance.ref('$pasta/${lote}_$i.jpg');
        enviados._limpezas.add(ref.delete);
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
