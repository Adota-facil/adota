import 'package:adota_facil/view/widgets/CarouselSlider_widget.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('uma imagem permanece estática; duas habilitam rotação', (tester) async {
    Widget tela(List<Widget> imagens) => MaterialApp(home: Scaffold(body:
      CarouselSliderWidget(altura: 100, items: imagens)));
    await tester.pumpWidget(tela([const Text('Primeira')]));
    expect(find.byType(CarouselSlider), findsNothing);
    expect(find.text('Primeira'), findsOneWidget);
    await tester.pumpWidget(tela([const Text('Primeira'), const Text('Segunda')]));
    expect(find.byType(CarouselSlider), findsOneWidget);
    final slider = tester.widget<CarouselSlider>(find.byType(CarouselSlider));
    expect(slider.options.autoPlay, isTrue);
    expect(slider.options.enableInfiniteScroll, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
