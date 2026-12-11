import 'package:adota_facil/controllers/perfil_pet_controller.dart';
import 'package:adota_facil/models/repositories/perfil_anunciante_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class PerfisFake implements PerfilAnuncianteReader {
  @override
  Future<Map<String, dynamic>?> perfilProprio(String uid) async => null;
}

class AvaliacoesFake implements AvaliacaoRepository {
  final valores = <double>[2, 4];

  @override
  Future<List<double>> notas(String anuncianteId) async => valores;

  @override
  Future<void> registrar({required String anuncianteId, required String avaliadorId, required double nota, required String comentario}) async {
    valores.add(nota);
  }
}

void main() {
  test('avaliação utiliza abstração e preserva validação e média', () async {
    final repo = AvaliacoesFake();
    final controller = PerfilPetController(perfis: PerfisFake(), avaliacoes: repo);
    addTearDown(controller.dispose);
    expect(await controller.avaliarAnunciante(anuncianteId: 'tutor', avaliadorId: 'tutor', nota: 5, comentario: ''), isFalse);
    expect(repo.valores, [2, 4]);
    expect(await controller.avaliarAnunciante(anuncianteId: 'tutor', avaliadorId: 'outro', nota: 3, comentario: ''), isTrue);
    expect(controller.quantidadeAvaliacoes, 3);
    expect(controller.mediaAvaliacao, 3.0);
  });
}
