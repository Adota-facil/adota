import 'dart:convert';

import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('o catálogo busca páginas públicas e preserva o cursor da API', () async {
    final cliente = MockClient((pedido) async {
      expect(pedido.url.path, '/animais');
      expect(pedido.url.queryParameters['categoria'], 'Gato');
      expect(pedido.headers['Authorization'], isNull);
      final primeira = pedido.url.queryParameters['cursor'] == null;
      if (!primeira) expect(pedido.url.queryParameters['cursor'], 'pagina-2');
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'itens': [
            {
              'id': primeira ? '1' : '2',
              'nome': primeira ? 'Téo' : 'Lua',
              'especie': 'Gato',
              'criadoEm': '2026-12-03T20:00:00Z',
            },
            {'id': 'privado', 'nome': 'Já adotado', 'adotado': true},
          ],
          'proximo': primeira ? 'pagina-2' : null,
        })),
        200,
      );
    });
    addTearDown(cliente.close);
    final repo = AnimalApiRepository(
      api: AdotaApiService(cliente: cliente, endereco: 'http://localhost:8000'),
    );
    final primeira = await repo.buscarPagina(categoria: 'Gato');
    expect(primeira.animais.single.nome, 'Téo');
    expect(primeira.temMais, isTrue);
    final segunda = await repo.buscarPagina(categoria: 'Gato', cursor: primeira.cursor);
    expect(segunda.animais.single.id, '2');
    expect(segunda.temMais, isFalse);
  });
  test('interrompe a paginação quando o servidor repete o cursor', () async {
    var chamadas = 0;
    final cliente = MockClient((pedido) async {
      chamadas++;
      return http.Response(jsonEncode({
        'itens': <Object>[],
        'proximo': 'repetido',
      }), 200);
    });
    addTearDown(cliente.close);
    final repo = AnimalApiRepository(
      api: AdotaApiService(cliente: cliente, endereco: 'http://localhost:8000'),
    );
    await expectLater(repo.buscarAnimais(), throwsStateError);
    expect(chamadas, 2);
  });

  test('não segue redirecionamentos de uma requisição API', () async {
    final cliente = MockClient((pedido) async {
      expect(pedido.followRedirects, isFalse);
      return http.Response('{}', 302, headers: {'location': 'https://outro.invalid'});
    });
    addTearDown(cliente.close);
    final api = AdotaApiService(cliente: cliente, endereco: 'https://api.example.test');
    await expectLater(api.solicitar('/animais', autenticado: false), throwsStateError);
  });
}
