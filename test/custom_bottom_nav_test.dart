import 'package:adota_facil/view/widgets/custom_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final largura in [280.0, 320.0, 393.0, 430.0]) {
    for (final escala in [1.0, 1.5, 2.0]) {
      for (final inset in [0.0, 24.0, 48.0]) {
        testWidgets(
          'barra sem estouro: largura $largura, texto $escala, inset $inset',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(largura, 720));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final acessos = <int>[];
            await tester.pumpWidget(
              MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(largura, 720),
                    padding: EdgeInsets.only(bottom: inset),
                    viewPadding: EdgeInsets.only(bottom: inset),
                    textScaler: TextScaler.linear(escala),
                  ),
                  child: Scaffold(
                    body: const SizedBox.expand(),
                    bottomNavigationBar: CustomBottomNav(
                      currentIndex: 0,
                      onTap: acessos.add,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            const rotulos = ['Início', 'Pets', 'Anunciar', 'Perfil', 'Config.'];
            for (final rotulo in rotulos) {
              final item = find.text(rotulo);
              expect(item, findsOneWidget);
              final area = tester.getRect(item);
              expect(area.bottom, lessThanOrEqualTo(720 - inset));
              expect(area.left, greaterThanOrEqualTo(0));
              expect(area.right, lessThanOrEqualTo(largura));
              await tester.tap(item);
              await tester.pump();
            }
            expect(acessos, [0, 1, 2, 3, 4]);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
