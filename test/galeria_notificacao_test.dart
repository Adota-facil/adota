import 'dart:async';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/controllers/notificacao_controller.dart';
import 'package:adota_facil/view/pages/galeria_pet_view.dart';
import 'package:adota_facil/view/pages/pet_notificacao_view.dart';
import 'package:adota_facil/view/widgets/notificacoes_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pet = PetModel(id: 'pet', nome: 'Lua', especie: 'Gato', statusSaude: '',
  idade: 'Adulto', porte: 'Pequeno', genero: 'femea');

class _Leitor implements AnimalReader {
  final Completer<PetModel> resposta = Completer<PetModel>();
  String? id;
  @override
  Future<PetModel> buscarPorId(String id) { this.id = id; return resposta.future; }
  @override
  Future<List<PetModel>> buscarAnimais() async => [];
  @override
  Future<List<PetModel>> buscarPorCategoria(String categoria) async => [];
  @override
  Future<List<PetModel>> buscarPorAnunciante(String anuncianteId) async => [];
}

void main() {
  test('galeria preserva ordem, elimina duplicatas e usa URLs migradas', () {
    final fotos = fotosDoPet(pet.copyWith(fotoUrl: 'a', fotos: ['a', 'b'], fotoBase64: 'legado'));
    expect(fotos.map((f) => f.url), ['a', 'b']);
    expect(fotos.every((f) => f.base64.isEmpty), isTrue);
    expect(fotosDoPet(pet.copyWith(fotoBase64: 'a', fotosBase64: ['a', 'b'])).map((f) => f.base64), ['a', 'b']);
    expect(fotosDoPet(pet), isEmpty);
  });

  testWidgets('galeria amplia e permite trocar a foto', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GaleriaPetView(nome: 'Lua',
      fotos: [(url: '', base64: 'inválida'), (url: '', base64: 'inválida2')])));
    expect(find.text('Lua • 1/2'), findsOneWidget);
    expect(tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first).maxScale, 4);
    await tester.tap(find.byTooltip('Próxima foto'));
    await tester.pumpAndSettle();
    expect(find.text('Lua • 2/2'), findsOneWidget);
  });

  test('notificação valida identificador e rejeita caminhos inválidos', () {
    expect(idPetNotificacao({'animalId': 'pet'}), 'pet');
    for (final valor in [null, 1, '', '..', 'a/b']) {
      expect(idPetNotificacao({'animalId': valor}), isNull);
    }
  });

  testWidgets('notificação consulta anúncio atualizado antes de abrir perfil', (tester) async {
    final leitor = _Leitor();
    await tester.pumpWidget(MaterialApp(home: PetNotificacaoView(animalId: 'pet',
      repositorio: leitor, construirPerfil: (p) => Scaffold(body: Text(p.nome)))));
    expect(leitor.id, 'pet');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    leitor.resposta.complete(pet);
    await tester.pumpAndSettle();
    expect(find.text('Lua'), findsOneWidget);
  });

  testWidgets('notificação de pet adotado não abre anúncio indisponível', (tester) async {
    final leitor = _Leitor();
    await tester.pumpWidget(MaterialApp(home: PetNotificacaoView(animalId: 'pet',
      repositorio: leitor, construirPerfil: (p) => Scaffold(body: Text(p.nome)))));
    leitor.resposta.complete(pet.copyWith(adotado: true));
    await tester.pumpAndSettle();
    expect(find.text('Lua'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);
  });

  testWidgets('toque na notificação interna devolve id do anúncio', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = NotificacaoController()..atualizarPets([pet]);
    String? escolhido;
    await tester.pumpWidget(ChangeNotifierProvider.value(value: controller,
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(body:
        TextButton(onPressed: () async {
          escolhido = await showModalBottomSheet<String>(context: context, isScrollControlled: true,
            builder: (_) => const NotificacoesSheet());
        }, child: const Text('Abrir notificações')))))));
    await tester.tap(find.text('Abrir notificações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lua'));
    await tester.pumpAndSettle();
    expect(escolhido, 'pet');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
