import 'package:adota_facil/main.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:adota_facil/view/widgets/CarouselSlider_widget.dart';
import 'package:adota_facil/view/widgets/appBar_Widget.dart';
import 'package:adota_facil/view/widgets/custom_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_controller_foto_test.dart' show FakeUsuarioRepository;
import 'widget_test.dart' show AnalyticsTeste, AuthVisitante, CatalogoVazio;

class _Catalogo extends CatalogoVazio {
  int chamadas = 0;
  @override
  Future<List<PetModel>> buscarAnimais() async { chamadas++; return []; }
}

class _Paginas implements AnimalPaginadoRepository {
  int chamadas = 0;
  @override
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor}) async {
    chamadas++;
    return PaginaAnimais(List.generate(20, (i) => PetModel(
      id: '$i', nome: 'Pet $i', especie: 'Gato', statusSaude: '',
      idade: 'Adulto', porte: 'Pequeno', genero: 'macho',
    )), null, false);
  }
}

void main() {
  for (final inset in [0.0, 48.0]) {
    testWidgets('gestos e rodapé sem espaço fixo com inset $inset', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 850);
      tester.view.padding = FakeViewPadding(bottom: inset);
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final paginas = _Paginas();
      final inicio = _Catalogo();
      await tester.pumpWidget(MyApp(
        animais: inicio, pesquisa: PesquisaAnimalRepository(repository: paginas),
        autenticacao: AuthVisitante(), usuarios: FakeUsuarioRepository(),
        analytics: AnalyticsTeste(), armazenamento: ArmazenamentoBase64(),
      ));
      await tester.pumpAndSettle();
      final banner = find.byType(CarouselSliderWidget).first;
      final gesto = await tester.startGesture(tester.getCenter(banner));
      await gesto.moveBy(const Offset(-55, 0));
      await tester.pump(const Duration(milliseconds: 250));
      await gesto.up();
      await tester.pumpAndSettle();
      expect(paginas.chamadas, 0);
      await tester.drag(banner, const Offset(-340, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<AppbarWidget>(find.byType(AppbarWidget)).leadingName, 'Pets');
      expect(paginas.chamadas, 1);
      final grade = find.byType(GridView);
      final menu = find.byType(CustomBottomNav);
      expect(tester.getBottomLeft(grade).dy, closeTo(tester.getTopLeft(menu).dy, 1));
      await tester.drag(grade, const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(grade).dy, closeTo(850 - inset, 1));
      expect(find.text('Anunciar').hitTestable(), findsNothing);
      await tester.drag(grade, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(grade).dy, closeTo(tester.getTopLeft(menu).dy, 1));
      await tester.drag(grade, const Offset(340, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<AppbarWidget>(find.byType(AppbarWidget)).leadingName, 'Adota Fácil');
      await tester.drag(find.byType(CarouselSliderWidget).first, const Offset(-340, 0));
      await tester.pumpAndSettle();
      expect(paginas.chamadas, 1);
      expect(inicio.chamadas, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
