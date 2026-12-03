import 'package:adota_facil/controllers/dashboard_controller.dart';
import 'package:adota_facil/models/repositories/dashboard_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeDashboardRepository extends DashboardRepository {
  bool falhar = false;
  Map<String,String>? recebidos;
  @override
  Future<Map<String,dynamic>> resumo({Map<String,String> filtros = const {}}) async {
    recebidos = filtros;
    if (falhar) throw StateError('Acesso administrativo necessário.');
    return {'totalAnimais':10,'adotados':4};
  }
}

void main() {
  test('carrega indicadores e conserva os filtros aplicados', () async {
    final repo = FakeDashboardRepository();
    final controller = DashboardController(repo);
    await controller.carregar(filtros: {'especie':'Gato'});
    expect(controller.dados?['totalAnimais'],10);
    expect(repo.recebidos,{'especie':'Gato'});
    expect(controller.filtrosAplicados,{'especie':'Gato'});
    expect(controller.carregando,false);
    expect(controller.erro,isNull);
    controller.dispose();
  });

  test('falha da API nao exibe dados anteriores', () async {
    final repo = FakeDashboardRepository();
    final controller = DashboardController(repo);
    await controller.carregar();
    repo.falhar = true;
    await controller.carregar();
    expect(controller.dados,isNull);
    expect(controller.erro,'Acesso administrativo necessário.');
    expect(controller.carregando,false);
    controller.dispose();
  });
}
