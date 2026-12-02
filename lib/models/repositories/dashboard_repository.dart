import 'package:adota_facil/services/adota_api_service.dart';

class DashboardRepository {
  final AdotaApiService _api;
  DashboardRepository({AdotaApiService? api}) : _api = api ?? AdotaApiService();

  Future<Map<String, dynamic>> resumo({Map<String, String> filtros = const {}}) =>
      _api.solicitar('/dashboard/resumo', filtros: filtros);
}
