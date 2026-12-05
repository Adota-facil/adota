import 'dart:async';

import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/controllers/pesquisa_animal_controller.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:adota_facil/services/cache_catalogo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show AnalyticsTeste, CatalogoVazio;

const foto = 'https://res.cloudinary.com/demo/image/upload/v1/pet.jpg';
PetModel pet(String id, {String especie = 'Cachorro'}) => PetModel(
  id: id, nome: id, especie: especie, statusSaude: '', idade: '',
  porte: '', genero: 'macho', fotoUrl: foto, fotos: [foto],
  usuarioNome: 'Nome não armazenado',
);

class CatalogoLento extends CatalogoVazio {
  final todos = Completer<List<PetModel>>();
  final gatos = Completer<List<PetModel>>();
  @override
  Future<List<PetModel>> buscarAnimais() => todos.future;
  @override
  Future<List<PetModel>> buscarPorCategoria(String categoria) => gatos.future;
}

class PaginaLenta implements AnimalPaginadoRepository {
  final resposta = Completer<PaginaAnimais>();
  @override
  Future<PaginaAnimais> buscarPagina({String? categoria, Object? cursor}) => resposta.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('cache persiste, separa ambientes e não guarda imagens base64 ou nome', () async {
    var agora = DateTime(2026, 12, 5);
    final cache = CacheCatalogo(escopo: 'teste', agora: () => agora);
    final outro = CacheCatalogo(escopo: 'outro', agora: () => agora);
    await cache.salvar('Todos', [pet('Lua'), pet('Misto').copyWith(fotoBase64: 'legado', fotosBase64: ['legado'])]);
    final lista = (await cache.ler('Todos'))!;
    final salvo = lista.first;
    expect(lista.last.fotoUrl, isEmpty);
    expect(lista.last.fotos, isEmpty);
    expect(lista.last.fotoBase64, isEmpty);
    expect(salvo.fotoUrl, foto);
    expect(salvo.fotoBase64, isEmpty);
    expect(salvo.fotosBase64, isEmpty);
    expect(salvo.usuarioNome, isEmpty);
    expect(await outro.ler('Todos'), isNull);
    expect(await cache.ler('Gato'), isNull);
    agora = agora.add(const Duration(hours: 24));
    expect(await cache.ler('Todos'), isNull);
  });

  test('limpeza invalida páginas; URLs privadas e externas não são persistidas', () async {
    final cache = CacheCatalogo(escopo: 'teste');
    final p = pet('Lua').copyWith(
      fotoUrl: 'https://res.cloudinary.com/demo/image/authenticated/v1/foto.jpg',
      fotos: [foto, 'https://example.test/imagem.jpg'],
    );
    await cache.salvar('Gato', [p]);
    final salvo = (await cache.ler('Gato'))!.single;
    expect(salvo.fotoUrl, isEmpty);
    expect(salvo.fotos, [foto]);
    expect(CacheCatalogo.urlPublicaCloudinary('$foto?token=abc'), isFalse);
    await cache.limpar();
    expect(await cache.ler('Gato'), isNull);
  });

  test('exibe cache enquanto a API está lenta e substitui pela resposta atual', () async {
    final cache = CacheCatalogo(escopo: 'teste');
    await cache.salvar('Todos', [pet('Anterior')]);
    final repo = CatalogoLento();
    final confirmados = <List<PetModel>>[];
    final controller = HomeController(repo, ArmazenamentoBase64(), AnalyticsTeste(),
      cache: cache, aoAtualizarAnimais: confirmados.add);
    addTearDown(controller.dispose);
    final carregamento = controller.carregarAnimais();
    await Future<void>.delayed(Duration.zero);
    expect(controller.animais.single.nome, 'Anterior');
    expect(controller.carregando, isTrue);
    expect(controller.exibindoCache, isTrue);
    expect(confirmados, isEmpty);
    repo.todos.complete([pet('Atual')]);
    await carregamento;
    expect(controller.animais.single.nome, 'Atual');
    expect(controller.exibindoCache, isFalse);
    expect(confirmados.single.single.nome, 'Atual');
    expect((await cache.ler('Todos'))!.single.nome, 'Atual');
  });

  test('falha de rede conserva a última consulta e sinaliza desatualização', () async {
    final cache = CacheCatalogo(escopo: 'teste');
    await cache.salvar('Todos', [pet('Anterior')]);
    final repo = CatalogoLento();
    final controller = HomeController(repo, ArmazenamentoBase64(), AnalyticsTeste(), cache: cache);
    addTearDown(controller.dispose);
    final carregamento = controller.carregarAnimais();
    await Future<void>.delayed(Duration.zero);
    repo.todos.completeError(StateError('Rede indisponível'));
    await carregamento;
    expect(controller.animais.single.nome, 'Anterior');
    expect(controller.exibindoCache, isTrue);
    expect(controller.erro, isNotNull);
    expect(controller.carregando, isFalse);
    expect(controller.temMais, isFalse);
  });

  test('resposta antiga não sobrescreve categoria selecionada posteriormente', () async {
    final repo = CatalogoLento();
    final controller = HomeController(repo, ArmazenamentoBase64(), AnalyticsTeste());
    addTearDown(controller.dispose);
    final todos = controller.carregarAnimais();
    final gatos = controller.filtrarPorCategoria('Gato');
    repo.gatos.complete([pet('Gato', especie: 'Gato')]);
    await gatos;
    repo.todos.complete([pet('Cão')]);
    await todos;
    expect(controller.animais.single.nome, 'Gato');
    expect(controller.categoriaSelecionada, 'Gato');
    expect(controller.carregando, isFalse);
  });

  test('pesquisa exibe somente resultados provisórios compatíveis e troca pela página atual', () async {
    final cache = CacheCatalogo(escopo: 'teste');
    await cache.salvar('Todos', [pet('Lua', especie: 'Gato'), pet('Boby')]);
    final repo = PaginaLenta();
    final pesquisa = PesquisaAnimalController(PesquisaAnimalRepository(repository: repo, cache: cache));
    addTearDown(pesquisa.dispose);
    final futuro = pesquisa.pesquisar(const FiltroPesquisaAnimal(categoria: 'Gato'));
    await Future<void>.delayed(Duration.zero);
    expect(pesquisa.animais.single.nome, 'Lua');
    expect(pesquisa.exibindoCache, isTrue);
    expect(pesquisa.carregando, isTrue);
    repo.resposta.complete(PaginaAnimais([pet('Mel', especie: 'Gato')], null, false));
    await futuro;
    expect(pesquisa.animais.single.nome, 'Mel');
    expect(pesquisa.exibindoCache, isFalse);
    expect((await cache.ler('Gato'))!.single.nome, 'Mel');
  });
}
