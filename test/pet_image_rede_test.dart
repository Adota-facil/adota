import 'package:adota_facil/view/widgets/pet_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('foto pública usa Image.network sem cache em disco', (tester) async {
    const url = 'https://res.cloudinary.com/adota/image/upload/v1/pet.jpg';
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: PetImageWidget(cachePublica: true, fotoUrl: url, width: 160, height: 120),
    )));
    final imagem = tester.widget<Image>(find.byType(Image));
    final provider = imagem.image;
    expect(provider, isA<ResizeImage>());
    expect((provider as ResizeImage).imageProvider, isA<NetworkImage>());
    expect((provider.imageProvider as NetworkImage).url, url);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem foto exibe a pata de substituição', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: PetImageWidget(cachePublica: true, width: 160, height: 120),
    )));
    expect(find.byIcon(Icons.pets), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
