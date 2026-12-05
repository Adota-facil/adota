import 'dart:typed_data';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;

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

  static Future<Uint8List> baixar(String url, {http.Client? cliente}) async {
    final uri = Uri.tryParse(url);
    if (uri == null) throw StateError('Endereço da foto inválido.');
    final cloudinary = uri.scheme == 'https' && uri.host == 'res.cloudinary.com' &&
        uri.userInfo.isEmpty && !uri.hasPort;
    final midiaDemo = adotaEmuladores && adotaApiPython && uri.scheme == 'http' &&
        ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host) &&
        uri.port == 8000 && uri.userInfo.isEmpty &&
        RegExp(r'^/midias/[a-f0-9]{32}
      final transporte = cliente ?? http.Client();
      try {
        final pedido = http.Request('GET', uri)..followRedirects = false;
        final resposta = await transporte.send(pedido).timeout(const Duration(seconds: 30));
        if (resposta.statusCode != 200 ||
            (resposta.contentLength ?? 0) > limiteBytes) {
          throw StateError('Foto indisponível ou muito grande.');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final trecho in resposta.stream.timeout(const Duration(seconds: 30))) {
          if (bytes.length + trecho.length > limiteBytes) {
            throw StateError('Foto muito grande.');
          }
          bytes.add(trecho);
        }
        if (bytes.isEmpty) throw StateError('Foto indisponível.');
        return bytes.takeBytes();
      } finally {
        if (cliente == null) transporte.close();
      }
    }
    if (uri.scheme != 'gs' &&
        !(uri.scheme == 'https' &&
          ['firebasestorage.googleapis.com', 'storage.googleapis.com'].contains(uri.host))) {
      throw StateError('Origem de foto não suportada.');
    }
    final bytes = await FirebaseStorage.instance.refFromURL(url).getData(limiteBytes);
    if (bytes == null || bytes.isEmpty) throw StateError('Foto indisponível.');
    return bytes;
  }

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
).hasMatch(uri.path);
    if (cloudinary || midiaDemo) {
      final transporte = cliente ?? http.Client();
      try {
        final pedido = http.Request('GET', uri)..followRedirects = false;
        final resposta = await transporte.send(pedido).timeout(const Duration(seconds: 30));
        if (resposta.statusCode != 200 ||
            (resposta.contentLength ?? 0) > limiteBytes) {
          throw StateError('Foto indisponível ou muito grande.');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final trecho in resposta.stream.timeout(const Duration(seconds: 30))) {
          if (bytes.length + trecho.length > limiteBytes) {
            throw StateError('Foto muito grande.');
          }
          bytes.add(trecho);
        }
        if (bytes.isEmpty) throw StateError('Foto indisponível.');
        return bytes.takeBytes();
      } finally {
        if (cliente == null) transporte.close();
      }
    }
    if (uri.scheme != 'gs' &&
        !(uri.scheme == 'https' &&
          ['firebasestorage.googleapis.com', 'storage.googleapis.com'].contains(uri.host))) {
      throw StateError('Origem de foto não suportada.');
    }
    final bytes = await FirebaseStorage.instance.refFromURL(url).getData(limiteBytes);
    if (bytes == null || bytes.isEmpty) throw StateError('Foto indisponível.');
    return bytes;
  }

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
