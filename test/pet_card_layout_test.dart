import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:adota_facil/view/pages/search_page_view.dart';
import 'package:adota_facil/view/widgets/pet_card_widget.dart';
import 'package:adota_facil/view/widgets/pet_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const pet = PetModel(id: 'teste', nome: 'Pet teste', especie: 'Gato',
    statusSaude: 'Vacinado', idade: 'Adulto', porte: 'Pequeno', genero: 'macho');

class _Animais implements AnimalPaginadoRepository {
  @override
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor}) async =>
      const PaginaAnimais([pet], null, false);
}

void main() {
  testWidgets('foto, nome e botão abrem os mesmos detalhes', (tester) async {
    var aberturas = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(
      width: 170, height: 250,
      child: PetCardWidget(pet: pet, onAbrirDetalhes: () => aberturas++),
    )))));
    await tester.tap(find.byType(PetImageWidget));
    await tester.tap(find.text('Pet teste'));
    await tester.tap(find.text('Ver detalhes'));
    expect(aberturas, 3);
  });

  testWidgets('card provisório não abre detalhes por nenhuma área', (tester) async {
    var aberturas = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(
      width: 170, height: 250,
      child: PetCardWidget(pet: pet, permitirDetalhes: false, onAbrirDetalhes: () => aberturas++),
    )))));
    await tester.tap(find.byType(PetImageWidget));
    await tester.tap(find.text('Pet teste'));
    await tester.tap(find.text('Aguardando atualização'));
    expect(aberturas, 0);
  });

  testWidgets('grade recupera espaço ao ocultar a navegação inferior', (tester) async {
    final repo = PesquisaAnimalRepository(repository: _Animais());
    Widget tela(bool nav) => MaterialApp(home: SearchPageView(
      repositorio: repo, mostrarNavegacao: nav,
    ));
    await tester.pumpWidget(tela(true));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).decoration?.fillColor, Colors.white);
    final visivel = tester.getRect(find.byType(GridView));
    await tester.pumpWidget(tela(false));
    await tester.pumpAndSettle();
    final oculta = tester.getRect(find.byType(GridView));
    expect(oculta.bottom - visivel.bottom, 92);
    expect(oculta.top, visivel.top);
    expect(tester.takeException(), isNull);
  });
}
