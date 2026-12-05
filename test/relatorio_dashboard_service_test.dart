import 'dart:convert';
import 'package:adota_facil/services/relatorio_dashboard_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final servico = RelatorioDashboardService();
  final dados = <String,dynamic>{
    'totalAnimais':10,'adotados':4,'caes':6,'gatos':4,
    'mensal':[{'mes':'2026-11','cadastrados':10,'adotados':4}],
    'localidades':{'Garanhuns, Pernambuco':9,'=1+1':1},
  };
  test('CSV UTF-8 inclui indicadores e protege formulas', () {
    final bytes = servico.gerarCsv(dados, {'especie':'Gato'});
    expect(bytes.take(3),[239,187,191]);
    final texto = utf8.decode(bytes.sublist(3));
    expect(texto,contains('"Adotados";"4"'));
    expect(texto,contains('"especie";"Gato"'));
    expect(texto,contains('"2026-11";"10";"4"'));
    expect(texto,contains('"\'=1+1";"1"'));
  });
  test('gera PDF valido com dados e filtros', () async {
    final bytes = await servico.gerarPdf(dados, {'especie':'Gato'});
    expect(ascii.decode(bytes.take(5).toList()),'%PDF-');
    expect(bytes.length,greaterThan(1000));
  });
  test('gera relatorios vazios sem falha', () async {
    expect(servico.gerarCsv({},{}),isNotEmpty);
    expect(await servico.gerarPdf({},{}),isNotEmpty);
  });
}
