import 'dart:convert';
import 'dart:typed_data';

import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdotaApiService {
  static const baseUrl = adotaEmuladores
      ? adotaApiPython
            ? 'http://$adotaHostEmuladores:8000'
            : 'http://$adotaHostEmuladores:5001/$adotaProjetoEmulado/southamerica-east1/api'
      : String.fromEnvironment('ADOTA_API_URL');

  final http.Client? cliente;
  final String endereco;

  const AdotaApiService({this.cliente, this.endereco = baseUrl});

  Future<Map<String, dynamic>> solicitar(
    String caminho, {
    Map<String, String> filtros = const {},
    Map<String, dynamic>? corpo,
    String? metodo,
    bool autenticado = true,
    bool renovarToken = false,
  }) => _enviar(
    caminho,
    filtros: filtros,
    metodo: metodo ?? (corpo == null ? 'GET' : 'POST'),
    autenticado: autenticado,
    renovarToken: renovarToken,
    json: corpo,
  );

  Future<Map<String, dynamic>> enviarFoto(Uint8List foto, {String? animal}) =>
      _enviar(
        '/fotos',
        filtros: {'animal': ?animal},
        metodo: 'POST',
        autenticado: true,
        foto: foto,
      );

  Future<Map<String, dynamic>> _enviar(
    String caminho, {
    required Map<String, String> filtros,
    required String metodo,
    required bool autenticado,
    bool renovarToken = false,
    Map<String, dynamic>? json,
    Uint8List? foto,
  }) async {
    if (endereco.isEmpty) {
      throw StateError('Configure ADOTA_API_URL para acessar a API.');
    }
    final uri = Uri.parse(
      '${endereco.replaceFirst(RegExp(r"/$"), "")}$caminho',
    ).replace(queryParameters: filtros);
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host))) {
      throw StateError('A API precisa utilizar HTTPS.');
    }
    final pedido = http.Request(metodo, uri)..followRedirects = false;
    if (autenticado) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken(renovarToken);
      if (token == null) throw StateError('Entre na sua conta.');
      pedido.headers['Authorization'] = 'Bearer $token';
    }
    if (json != null) {
      pedido.headers['Content-Type'] = 'application/json';
      pedido.body = jsonEncode(json);
    } else if (foto != null) {
      pedido.headers['Content-Type'] = 'application/octet-stream';
      pedido.bodyBytes = foto;
    }
    final transporte = cliente ?? http.Client();
    try {
      final resposta = await transporte
          .send(pedido)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 90));
      final Object? dados;
      try {
        dados = jsonDecode(utf8.decode(resposta.bodyBytes));
      } on FormatException {
        throw StateError('Não foi possível consultar a API.');
      }
      if (resposta.statusCode != 200 || dados is! Map<String, dynamic>) {
        throw StateError(
          dados is Map && dados['erro'] is String
              ? dados['erro'] as String
              : 'Não foi possível consultar a API.',
        );
      }
      return dados;
    } finally {
      if (cliente == null) transporte.close();
    }
  }
}
