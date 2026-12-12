import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

AnimalRepository repositorioDeAnimais() =>
    adotaApiPython ? AnimalApiRepository() : AnimalRepositoryImpl();

AnimalPaginadoRepository repositorioPaginadoDeAnimais() =>
    adotaApiPython ? AnimalApiRepository() : AnimalRepositoryImpl();

class AnimalApiRepository implements AnimalRepository, AnimalPaginadoRepository, AnunciosPublicosReader {
  final AdotaApiService api;

  final String? Function()? uidAtual;
  const AnimalApiRepository({this.api = const AdotaApiService(), this.uidAtual});

  Future<PaginaAnimais> _buscar({
    String? categoria,
    String? anunciante,
    Object? cursor,
    bool meus = false,
  }) async {
    if (cursor != null && cursor is! String) throw ArgumentError('Cursor incompatível.');
    final resposta = await api.solicitar(
      meus ? '/meus-animais' : '/animais',
      autenticado: meus,
      filtros: {
        'categoria': ?categoria,
        if (!meus && anunciante != null) 'anunciante': anunciante,
        if (cursor is String) 'cursor': cursor,
      },
    );
    final itens = (resposta['itens'] as List<dynamic>)
        .map((item) => PetModel.fromJson(item as Map<String, dynamic>))
        .toList();
    final visiveis = anunciante == null ? itens.where((pet) => !pet.adotado).toList()
        : filtrarAnunciosDoTutor(itens, anunciante, incluirAdotados: meus);
    final proximo = resposta['proximo'];
    return PaginaAnimais(visiveis, proximo, proximo != null);
  }

  @override
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor}) =>
      _buscar(categoria: categoria, cursor: cursor);

  @override
  Future<PaginaAnimais> buscarPublicosPorAnunciante(String anuncianteId, {Object? cursor}) {
    if (anuncianteId.isEmpty) return Future.error(ArgumentError('Anunciante inválido.'));
    return _buscar(anunciante: anuncianteId, cursor: cursor);
  }

  Future<List<PetModel>> _buscarTodos({String? categoria, String? anunciante, bool meus = false}) async {
    final animais = <PetModel>[];
    Object? cursor;
    final cursores = <Object>{};
    do {
      final pagina = await _buscar(categoria: categoria, anunciante: anunciante, cursor: cursor, meus: meus);
      animais.addAll(pagina.animais);
      cursor = pagina.cursor;
      if (cursor != null && !cursores.add(cursor)) {
        throw StateError('A paginação retornou um cursor repetido.');
      }
    } while (cursor != null);
    return animais;
  }

  @override
  Future<List<PetModel>> buscarAnimais() => _buscarTodos();

  @override
  Future<List<PetModel>> buscarPorCategoria(String categoria) =>
      _buscarTodos(categoria: categoria);

  @override
  Future<List<PetModel>> buscarPorAnunciante(String anuncianteId) async {
    exigirTitularDosAnuncios(anuncianteId, uidAtual != null ? uidAtual!() : FirebaseAuth.instance.currentUser?.uid);
    final pets = await _buscarTodos(anunciante: anuncianteId, meus: true);
    pets.sort((a, b) => (b.criadoEm?.millisecondsSinceEpoch ?? -1)
        .compareTo(a.criadoEm?.millisecondsSinceEpoch ?? -1));
    return pets;
  }

  @override
  Future<PetModel> buscarPorId(String id) async {
    final pet = PetModel.fromJson(await api.solicitar(_caminho(id), autenticado: false));
    if (pet.id != id || pet.adotado) throw StateError('Animal não encontrado.');
    return pet;
  }

  @override
  Future<void> cadastrarAnimal(PetModel animal) async {
    await api.solicitar('/animais', corpo: {
      'id': animal.id.isEmpty ? gerarNovoId() : animal.id,
      ..._dados(animal),
    });
  }

  @override
  Future<void> atualizarAnimal(PetModel animal) async {
    if (animal.id.isEmpty) throw ArgumentError('O animal precisa de um id.');
    await api.solicitar(_caminho(animal.id), metodo: 'PUT', corpo: _dados(animal));
  }

  @override
  Future<void> marcarComoAdotado(String id, bool adotado) async {
    await api.solicitar('${_caminho(id)}/adocao',
        metodo: 'PATCH', corpo: {'adotado': adotado});
  }

  @override
  Future<void> excluirAnimal(String id) async {
    await api.solicitar(_caminho(id), metodo: 'DELETE');
  }

  @override
  String gerarNovoId() => FirebaseFirestore.instance.collection('animais').doc().id;

  String _caminho(String id) => '/animais/${Uri.encodeComponent(id)}';

  Map<String, dynamic> _dados(PetModel pet) => {
    'nome': pet.nome, 'especie': pet.especie, 'statusSaude': pet.statusSaude,
    'idade': pet.idade, 'porte': pet.porte, 'genero': pet.genero, 'raca': pet.raca,
    'descricao': pet.descricao, 'localizacao': pet.localizacao,
    'fotoUrl': pet.fotoUrl, 'fotos': pet.fotos,
  };
}
