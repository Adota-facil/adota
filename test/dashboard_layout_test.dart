import 'package:adota_facil/models/repositories/dashboard_repository.dart';
import 'package:adota_facil/view/pages/dashboard_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class DashboardTesteRepository extends DashboardRepository {
  Map<String, String> filtrosRecebidos = {};
  int consultas = 0;

  @override
  Future<Map<String, dynamic>> resumo({Map<String, String> filtros = const {}}) async {
    filtrosRecebidos = filtros;
    consultas++;
    return {
      'totalAnimais': 13, 'adotados': 3, 'disponiveis': 10,
      'arquivados': 0, 'taxaAdocao': 23.1, 'caes': 7, 'gatos': 6,
      'outros': 0, 'usuarios': 14, 'anunciantes': 3,
      'ongs': 1, 'solicitacoes': 5, 'solicitacoesPendentes': 2,
      'vacinados': 5, 'castrados': 3, 'machos': 6, 'femeas': 7,
      'aguardando90Dias': 1, 'tempoMedioDias': 20, 'adocoesSemData': 0,
      'mensal': List.generate(12, (i) => {
        'mes': '2026-${(i + 1).toString().padLeft(2, '0')}',
        'cadastrados': i, 'adotados': i ~/ 2,
      }),
      'transicoes': <Map<String, dynamic>>[],
      'localidades': {for (var i = 0; i < 12; i++) 'Cidade $i': 12 - i},
    };
  }
}

Future<void> abrir(WidgetTester tester, DashboardTesteRepository repo, double largura,
    {double escala = 1}) async {
  await tester.binding.setSurfaceSize(Size(largura, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
      child: child!,
    ),
    home: DashboardView(repositorio: repo),
  ));
  await tester.pumpAndSettle();
}

Future<void> aba(WidgetTester tester, String nome) async {
  final destino = find.widgetWithText(ChoiceChip, nome);
  await tester.ensureVisible(destino);
  await tester.tap(destino);
  await tester.pumpAndSettle();
}

void main() {
  for (final largura in [320.0, 430.0, 800.0]) {
    testWidgets('dashboard compacto sem overflow em ${largura.toInt()} px', (tester) async {
      final repo = DashboardTesteRepository();
      await abrir(tester, repo, largura);
      expect(find.text('Resumo dos animais'), findsOneWidget);
      expect(find.text('Cadastrados'), findsOneWidget);
      expect(find.text('Indicadores globais, sem filtros.'), findsNothing);
      await aba(tester, 'Animais');
      expect(find.text('Perfil dos animais'), findsOneWidget);
      await aba(tester, 'Histórico');
      expect(find.text('Evolução das adoções'), findsOneWidget);
      expect(find.text('2026-01'), findsNothing);
      await aba(tester, 'Usuários');
      expect(find.text('Indicadores globais, sem filtros.'), findsOneWidget);
      expect(repo.consultas, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('filtros somente alteram a consulta ao aplicar', (tester) async {
    final repo = DashboardTesteRepository();
    await abrir(tester, repo, 430);
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Cidade / estado'), 'Recife');
    expect(repo.consultas, 1);
    await tester.tap(find.text('Aplicar filtros'));
    await tester.pumpAndSettle();
    expect(repo.filtrosRecebidos, {'localizacao': 'Recife'});
    expect(repo.consultas, 2);
    expect(find.text('Recife'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('histórico expande em lotes sem perder os meses anteriores', (tester) async {
    final repo = DashboardTesteRepository();
    await abrir(tester, repo, 430);
    await aba(tester, 'Histórico');
    final verMais = find.text('Ver mais meses (6/12)');
    await tester.scrollUntilVisible(verMais, 300, scrollable: find.descendant(
      of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await tester.tap(verMais);
    await tester.pumpAndSettle();
    final menos = find.text('Mostrar menos meses');
    await tester.scrollUntilVisible(menos, 300, scrollable: find.descendant(
      of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    expect(menos, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard suporta fonte ampliada', (tester) async {
    await abrir(tester, DashboardTesteRepository(), 320, escala: 1.5);
    await aba(tester, 'Usuários');
    expect(tester.takeException(), isNull);
  });
}
