import 'package:flutter/foundation.dart';
import 'package:adota_facil/models/repositories/dashboard_repository.dart';

class DashboardController extends ChangeNotifier {
  final DashboardRepository repository;
  DashboardController(this.repository);
  Map<String, dynamic>? dados;
  Map<String, String> filtrosAplicados = const {};
  String? erro;
  bool carregando = false;
  bool _encerrado = false;

  Future<void> carregar({Map<String, String> filtros = const {}}) async {
    if (carregando || _encerrado) return;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      dados = await repository.resumo(filtros: filtros);
      filtrosAplicados = Map.unmodifiable(filtros);
    } catch (e) {
      dados = null;
      erro = e is StateError ? e.message.toString() : 'Não foi possível consultar a API.';
    } finally {
      carregando = false;
      if (!_encerrado) notifyListeners();
    }
  }

  @override
  void dispose() {
    _encerrado = true;
    super.dispose();
  }
}
