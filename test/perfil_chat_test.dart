import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:adota_facil/view/pages/conversas_view.dart';
import 'package:adota_facil/view/pages/perfil_anunciante_view.dart';
import 'package:adota_facil/view/widgets/card_anunciante_widget.dart';
import 'package:adota_facil/view/widgets/avaliacoes_anunciante_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const pet = PetModel(id: 'pet', nome: 'Lua', especie: 'Gato', statusSaude: '',
    idade: 'Adulto', porte: 'Pequeno', genero: 'femea', anuncianteId: 'tutor',
    localizacao: 'Garanhuns');

class _Api extends AdotaApiService {
  final List<Map<String, dynamic>> mensagens = [];
  final List<Map<String, String>> filtros = [];
  Map<String, dynamic>? denuncia;

  @override
  Future<Map<String, dynamic>> solicitar(String caminho, {
    Map<String, String> filtros = const {}, Map<String, dynamic>? corpo,
    String? metodo, bool autenticado = true, bool renovarToken = false,
  }) async {
    this.filtros.add(filtros);
    if (caminho.endsWith('/denunciar')) { denuncia = corpo; return {'status': 'ok'}; }
    if (caminho.endsWith('/avaliacoes')) return {'itens': [{'id': 'a', 'nota': 5, 'comentario': 'Ótimo atendimento'}], 'proximo': null};
    if (caminho == '/animais') return {'itens': [
      pet.toJson(), pet.copyWith(id: 'adotado', nome: 'Já adotado', adotado: true).toJson(),
      pet.copyWith(id: 'outro', nome: 'Outro tutor', anuncianteId: 'outro').toJson(),
    ], 'proximo': null};
    if (caminho == '/conversas') return {'itens': [
      {'id': 'c', 'nome': 'Tutor', 'petNome': 'Lua', 'atualizadoEm': '2026-12-07'},
    ], 'proximo': null};
    if (corpo != null) {
      mensagens.add({'id': corpo['id'], 'texto': corpo['texto'], 'minha': true,
        'criadoEm': '2026-12-07T12:00:00Z'});
      return {'status': 'ok'};
    }
    return {'itens': mensagens, 'proximo': null};
  }
}

void main() {
  testWidgets('lista mostra nota e comentário sem identificar avaliador', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AvaliacoesAnuncianteWidget(anuncianteId: 'tutor', api: _Api()))));
    await tester.tap(find.text('Avaliações e comentários'));
    await tester.pumpAndSettle();
    expect(find.text('Ótimo atendimento'), findsOneWidget);
    expect(find.text('★ 5 / 5'), findsOneWidget);
  });

  testWidgets('chat encaminha denúncia sem mensagens ou alvo fornecido pelo cliente', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: ChatAdocaoView(conversaId: 'c', nome: 'Tutor', petNome: 'Lua', api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Denunciar participante'));
    await tester.pumpAndSettle();
    final campo = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    expect(campo, findsOneWidget);
    await tester.enterText(campo, 'Motivo de teste');
    await tester.pumpAndSettle();
    final enviar = find.widgetWithText(FilledButton, 'Enviar denúncia');
    expect(tester.widget<FilledButton>(enviar).onPressed, isNotNull);
    await tester.ensureVisible(enviar);
    await tester.tap(enviar);
    await tester.pumpAndSettle();
    expect(api.denuncia, {'motivo': 'Motivo de teste'});
    expect(find.text('Denúncia encaminhada para análise.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('perfil mostra só animais disponíveis do mesmo anunciante', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: PerfilAnuncianteView(
      pet: pet, nome: 'Tutor', quantidadeAvaliacoes: 1, mediaAvaliacao: 5, api: api,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Ótimo atendimento'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Lua'), 100, scrollable: find.byType(Scrollable).first);
    expect(find.text('Lua'), findsOneWidget);
    expect(find.text('Já adotado'), findsNothing);
    expect(find.text('Outro tutor'), findsNothing);
    expect(api.filtros.first, {'anunciante': 'tutor'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('card oferece acesso ao perfil e chat', (tester) async {
    var perfil = 0, contato = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: CardAnuncianteWidget(
      nomeAnunciante: 'Tutor', localizacao: 'Garanhuns', quantidadeAvaliacoes: 0, mediaAvaliacao: 0,
      eDonoDoPet: false, onAvaliarTapped: () {}, onContatoPressed: () => contato++,
      onPerfilPressed: () => perfil++,
    )))));
    await tester.tap(find.byType(CircleAvatar));
    await tester.tap(find.text('Tutor'));
    await tester.tap(find.text('Ver perfil e animais'));
    await tester.tap(find.text('Entrar em contato'));
    expect(perfil, 3);
    expect(contato, 1);
  });

  testWidgets('caixa de conversas permite abrir e enviar mensagem', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: ConversasView(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutor'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Olá!');
    await tester.tap(find.byTooltip('Enviar mensagem'));
    await tester.pumpAndSettle();
    expect(find.text('Olá!'), findsOneWidget);
    expect(api.mensagens.single['texto'], 'Olá!');
    expect(api.mensagens.single['id'], matches(RegExp(r'^[a-f0-9]{32}$')));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
