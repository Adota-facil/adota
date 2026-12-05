import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:flutter/foundation.dart';

class PesquisaAnimalController extends ChangeNotifier {
  final PesquisaAnimalRepository _repository;
  PesquisaAnimalController(this._repository);

  List<PetModel> animais = [];
  FiltroPesquisaAnimal _filtro = const FiltroPesquisaAnimal();
  Object? _cursor;
  bool temMais = true, carregando = false, _encerrado = false;
  bool exibindoCache = false;
  String? erro;
  int _geracao = 0;

  Future<void> pesquisar(FiltroPesquisaAnimal filtro) async {
    _geracao++;
    _filtro = filtro;
    _cursor = null;
    animais = [];
    exibindoCache = false;
    temMais = true;
    await _carregar(_geracao, primeira: true);
  }

  Future<void> carregarMais() async {
    if (!carregando && temMais) {
      await _carregar(_geracao, primeira: _cursor == null || exibindoCache);
    }
  }

  Future<void> _carregar(int geracao, {required bool primeira}) async {
    if (_encerrado) return;
    final filtro = _filtro;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      if (primeira && animais.isEmpty && _repository.cache != null) {
        final cache = _repository.cache!;
        final categoria = filtro.categoria.isEmpty ? 'Todos' : filtro.categoria;
        final salvos = await cache.ler(categoria) ??
            (categoria == 'Todos' ? null : await cache.ler('Todos'));
        if (_encerrado || geracao != _geracao) return;
        if (salvos != null) {
          animais = salvos.where(filtro.corresponde).toList();
          exibindoCache = animais.isNotEmpty;
          notifyListeners();
        }
      }
      final pagina = await _repository.pesquisar(filtro, cursor: primeira ? null : _cursor);
      if (_encerrado || geracao != _geracao) return;
      final anteriores = primeira ? <PetModel>[] : animais;
      final ids = anteriores.map((p) => p.id).toSet();
      animais = [...anteriores, ...pagina.animais.where((p) => ids.add(p.id))];
      _cursor = pagina.cursor;
      temMais = pagina.temMais;
      exibindoCache = false;
    } catch (_) {
      if (!_encerrado && geracao == _geracao) erro = 'Não foi possível pesquisar. Tente novamente.';
    } finally {
      if (!_encerrado && geracao == _geracao) {
        carregando = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _encerrado = true;
    _geracao++;
    super.dispose();
  }
}
