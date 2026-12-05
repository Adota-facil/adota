import 'package:adota_facil/services/armazenamento_fotos_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const url = 'https://res.cloudinary.com/demo/image/upload/foto.jpg';

  test('baixa fotos do Cloudinary sem enviar credenciais', () async {
    final cliente = MockClient((pedido) async {
      expect(pedido.url.toString(), url);
      expect(pedido.headers['Authorization'], isNull);
      expect(pedido.followRedirects, isFalse);
      return http.Response.bytes([1, 2, 3], 200);
    });
    addTearDown(cliente.close);
    expect(await ArmazenamentoFotosService.baixar(url, cliente: cliente), [1, 2, 3]);
  });

  test('recusa host externo, redirecionamento e tamanho excessivo', () async {
    final cliente = MockClient((pedido) async {
      if (pedido.url.path.endsWith('grande.jpg')) {
        return http.Response.bytes([1], 200, headers: {'content-length': '6000000'});
      }
      return http.Response('', 302, headers: {'location': 'https://externo.invalid'});
    });
    addTearDown(cliente.close);
    await expectLater(ArmazenamentoFotosService.baixar('https://externo.invalid/foto.jpg', cliente: cliente), throwsStateError);
    await expectLater(ArmazenamentoFotosService.baixar(url, cliente: cliente), throwsStateError);
    await expectLater(ArmazenamentoFotosService.baixar(url.replaceAll('foto.jpg', 'grande.jpg'), cliente: cliente), throwsStateError);
  });
}
