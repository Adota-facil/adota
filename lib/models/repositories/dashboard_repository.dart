import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class DashboardRepository {
  static const baseUrl = String.fromEnvironment('ADOTA_API_URL');

  Future<Map<String, dynamic>> resumo({Map<String, String> filtros = const {}}) async {
    if (baseUrl.isEmpty) throw StateError('Configure ADOTA_API_URL para acessar a API.');
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null) throw StateError('Sessão expirada.');
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r"/$"), "")}/dashboard/resumo')
        .replace(queryParameters: filtros);
    if (uri.scheme != 'https' && uri.host != 'localhost' && uri.host != '10.0.2.2' && uri.host != '127.0.0.1') {
      throw StateError('A API precisa utilizar HTTPS.');
    }
    final resposta = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    if (resposta.statusCode == 403) throw StateError('Acesso administrativo necessário.');
    if (resposta.statusCode != 200) throw StateError('Não foi possível carregar os indicadores.');
    return Map<String, dynamic>.from(jsonDecode(resposta.body) as Map);
  }
}
