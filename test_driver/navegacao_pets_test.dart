import 'dart:convert';
import 'package:adota_facil/main.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:adota_facil/view/widgets/CarouselSlider_widget.dart';
import 'package:adota_facil/view/widgets/appBar_Widget.dart';
import 'package:adota_facil/view/widgets/custom_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../test/auth_controller_foto_test.dart' show FakeUsuarioRepository;
import '../test/widget_test.dart'
    show AnalyticsTeste, AuthVisitante, CatalogoVazio;

void main() {
  for (final inset in [0.0, 48.0]) {
    testWidgets('gesto no banner e rodapé do catálogo com inset $inset', (
      tester,
    ) async {
      final view = tester.view;
      view.devicePixelRatio = 1;
      view.physicalSize = const Size(393, 850);
      view.padding = FakeViewPadding(bottom: inset);
      view.viewPadding = FakeViewPadding(bottom: inset);
      addTearDown(view.reset);
      SharedPreferences.setMockInitialValues({});
      var buscas = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MyApp(
              animais: CatalogoVazio(),
              autenticacao: AuthVisitante(),
              usuarios: FakeUsuarioRepository(),
              analytics: AnalyticsTeste(),
              armazenamento: ArmazenamentoBase64(),
            ),
          );
          await tester.pumpAndSettle();
          final tituloInicial = tester
              .widget<AppbarWidget>(find.byType(AppbarWidget))
              .leadingName;
          final banner = find.byType(CarouselSliderWidget).first;
          final gesto = await tester.startGesture(tester.getCenter(banner));
          await gesto.moveBy(const Offset(-55, 0));
          await tester.pump(const Duration(milliseconds: 250));
          await gesto.up();
          await tester.pumpAndSettle();
          expect(buscas, 0);
          await tester.drag(banner, const Offset(-340, 0));
          await tester.pumpAndSettle();
          expect(
            tester.widget<AppbarWidget>(find.byType(AppbarWidget)).leadingName,
            'Pets',
          );
          final grade = find.byType(GridView);
          final menu = find.byType(CustomBottomNav);
          expect(
            tester.getBottomLeft(grade).dy,
            closeTo(tester.getTopLeft(menu).dy, 1),
          );
          await tester.drag(grade, const Offset(0, -320));
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(grade).dy, closeTo(850 - inset, 1));
          expect(find.text('Anunciar').hitTestable(), findsNothing);
          await tester.drag(grade, const Offset(0, 120));
          await tester.pumpAndSettle();
          expect(
            tester.getBottomLeft(grade).dy,
            closeTo(tester.getTopLeft(menu).dy, 1),
          );
          await tester.drag(grade, const Offset(340, 0));
          await tester.pumpAndSettle();
          expect(
            tester.widget<AppbarWidget>(find.byType(AppbarWidget)).leadingName,
            tituloInicial,
          );
          expect(buscas, 1);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((_) async {
          buscas++;
          return http.Response(
            jsonEncode({
              'itens': List.generate(
                20,
                (i) => {'id': '$i', 'nome': 'Pet $i', 'especie': 'Gato'},
              ),
            }),
            200,
          );
        }),
      );
    });
  }
}
