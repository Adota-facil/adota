import 'dart:convert';

import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdotaApiService {
  static const baseUrl = adotaEmuladores
      ? 'http://$adotaHostEmuladores:5001/$adotaProjetoEmulado/southamerica-east1/api'
      : String.fromEnvironment('ADOTA_API_URL');

  Future<Map<String, dynamic>> solicitar(String caminho, {Map<String, String> filtros = const {}, Map<String, dynamic>? corpo}) async {
    if (baseUrl.isEmpty) throw StateError('Configure ADOTA_API_URL para acessar a API.');
    final usuario = FirebaseAuth.instance.currentUser;
    final token = await usuario?.getIdToken();
    if (token == null) throw StateError('Entre na sua conta.');
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r"/$"), "")}$caminho').replace(queryParameters: filtros);
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && ['localhost','127.0.0.1','10.0.2.2'].contains(uri.host))) {
      throw StateError('A API precisa utilizar HTTPS.');
    }
    final headers = {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
    final resposta = await (corpo == null ? http.get(uri, headers: headers) : http.post(uri, headers: headers, body: jsonEncode(corpo))).timeout(const Duration(seconds: 20));
    if (resposta.statusCode != 200) {
      final erro = jsonDecode(resposta.body);
      throw StateError(erro is Map && erro['erro'] is String ? erro['erro'] : 'Não foi possível consultar a API.');
    }
    return Map<String, dynamic>.from(jsonDecode(resposta.body) as Map);
  }
}
