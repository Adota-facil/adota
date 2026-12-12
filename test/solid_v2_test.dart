import 'dart:typed_data';
import 'package:adota_facil/services/armazenamento_fotos_service.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class DestinoFake implements DestinoFotoAnimal {
  int chamadas = 0;
  int limpezas = 0;
  bool falhar = false;
  @override
  Future<String> enviar(Uint8List bytes, {required String pasta, required String nome, required void Function(Future<void> Function()) registrarLimpeza}) async {
    chamadas++;
    if (falhar && chamadas == 2) throw StateError('falha simulada');
    registrarLimpeza(() async { limpezas++; });
    return 'https://example.invalid/$nome';
  }
}

void main() {
  test('envio usa destino injetado e rejeita sessão de outro titular', () async {
    final destino = DestinoFake();
    final servico = ArmazenamentoFotosService(destino: destino, uidAtual: () => 'tutor');
    await expectLater(servico.salvar(uid: 'outro', pasta: 'pets/tutor/pet', fotos: [Uint8List.fromList([1])]), throwsStateError);
    expect(destino.chamadas, 0);
    final resultado = await servico.salvar(uid: 'tutor', pasta: 'pets/tutor/pet', fotos: [Uint8List.fromList([1])]);
    expect(resultado.urls, hasLength(1));
    await resultado.limpar();
    expect(destino.limpezas, 1);
  });

  test('falha parcial limpa apenas os envios registrados', () async {
    final destino = DestinoFake()..falhar = true;
    final servico = ArmazenamentoFotosService(destino: destino, uidAtual: () => 'tutor');
    await expectLater(servico.salvar(uid: 'tutor', pasta: 'pets/tutor/pet', fotos: [Uint8List.fromList([1]), Uint8List.fromList([2])]), throwsStateError);
    expect(destino.chamadas, 2);
    expect(destino.limpezas, 1);
  });

  test('repositório API rejeita cursor incompatível antes de acessar rede', () async {
    final AnimalPaginadoRepository repo = const AnimalApiRepository();
    await expectLater(repo.buscarPagina(cursor: Object()), throwsArgumentError);
  });
}
