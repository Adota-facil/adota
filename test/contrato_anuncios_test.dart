import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

const pet = PetModel(id: 'pet', nome: 'Lua', especie: 'Gato', statusSaude: '', idade: '', porte: '', genero: 'femea', anuncianteId: 'tutor');
final animais = [pet, pet.copyWith(id: 'adotado', adotado: true), pet.copyWith(id: 'outro', anuncianteId: 'outro')];

class ApiFake extends AdotaApiService {
  String? caminhoConsultado;
  bool? autenticadoConsultado;
  Map<String, String>? filtrosConsultados;
  @override
  Future<Map<String, dynamic>> solicitar(String caminho, {Map<String, String> filtros = const {}, Map<String, dynamic>? corpo, String? metodo, bool autenticado = true, bool renovarToken = false}) async {
    caminhoConsultado = caminho;
    autenticadoConsultado = autenticado;
    filtrosConsultados = filtros;
    return {'itens': animais.map((p) => p.toJson()).toList(), 'proximo': null};
  }
}

void main() {
  test('política comum exclui adotados de consultas públicas e preserva os do titular', () {
    expect(filtrarAnunciosDoTutor(animais, 'tutor', incluirAdotados: false).map((p) => p.id), ['pet']);
    expect(filtrarAnunciosDoTutor(animais, 'tutor', incluirAdotados: true).map((p) => p.id), ['pet', 'adotado']);
    expect(() => exigirTitularDosAnuncios('tutor', null), throwsStateError);
    expect(() => exigirTitularDosAnuncios('tutor', 'outro'), throwsStateError);
    expect(() => exigirTitularDosAnuncios('tutor', 'tutor'), returnsNormally);
  });
  test('contratos API público e próprio usam rotas e visibilidades distintas', () async {
    final api = ApiFake();
    final repo = AnimalApiRepository(api: api, uidAtual: () => 'tutor');
    final AnunciosPublicosReader publico = repo;
    final pagina = await publico.buscarPublicosPorAnunciante('tutor');
    expect(api.caminhoConsultado, '/animais');
    expect(api.autenticadoConsultado, isFalse);
    expect(api.filtrosConsultados, {'anunciante': 'tutor'});
    expect(pagina.animais.map((p) => p.id), ['pet']);
    expect(pagina.cursor, isNull);
    expect(pagina.temMais, isFalse);
    final AnunciosPropriosReader proprio = repo;
    final meus = await proprio.buscarPorAnunciante('tutor');
    expect(api.caminhoConsultado, '/meus-animais');
    expect(api.autenticadoConsultado, isTrue);
    expect(meus.map((p) => p.id), unorderedEquals(['pet', 'adotado']));
    await expectLater(proprio.buscarPorAnunciante('outro'), throwsStateError);
  });
}
