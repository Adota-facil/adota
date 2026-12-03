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
  String? erro;
  int _geracao = 0;

  Future<void> pesquisar(FiltroPesquisaAnimal filtro) async {
    _geracao++;
    _filtro = filtro;
    _cursor = null;
    animais = [];
    temMais = true;
    await _carregar(_geracao);
  }

  Future<void> carregarMais() async {
    if (!carregando && temMais) await _carregar(_geracao);
  }

  Future<void> _carregar(int geracao) async {
    if (_encerrado) return;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      final pagina = await _repository.pesquisar(_filtro, cursor: _cursor);
      if (_encerrado || geracao != _geracao) return;
      final ids = animais.map((p)=>p.id).toSet();
      animais = [...animais, ...pagina.animais.where((p)=>ids.add(p.id))];
      _cursor = pagina.cursor;
      temMais = pagina.temMais;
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
  void dispose() { _encerrado = true; super.dispose(); }
}
