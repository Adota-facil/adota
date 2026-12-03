import 'dart:io';
import 'dart:typed_data';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/armazenamento_fotos_service.dart';
import 'package:adota_facil/controllers/home_controller_interfaces.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:adota_facil/services/estrategia_armazenamento_foto.dart';
import 'package:flutter/material.dart';

class HomeController extends ChangeNotifier
    implements ListaAnimaisController, CadastroAnimalController {
  static const String categoriaTodos = 'Todos';

  static const String _erroCarregarAnimais =
      'Não foi possível carregar os animais.';
  static const String _erroFiltrarCategoria =
      'Não foi possível carregar os animais dessa categoria.';
  static const String _erroCadastrarAnimal =
      'Não foi possível cadastrar o animal.';

  final AnimalRepository _repository;
  final EstrategiaArmazenamentoFoto _estrategiaFoto;
  final AnalyticsService _analytics;

  final void Function(List<PetModel>)? _aoAtualizarAnimais;

  HomeController(
    this._repository,
    this._estrategiaFoto,
    this._analytics, {
    this._aoAtualizarAnimais,
  });

  List<PetModel> _animais = [];
  Object? _cursor;
  bool _temMais = false;
  bool _carregandoMais = false;
  int _geracao = 0;
  bool get temMais => _temMais;
  bool get carregandoMais => _carregandoMais;

  @override
  List<PetModel> get animais => List.unmodifiable(_animais);

  String _categoriaSelecionada = categoriaTodos;
  @override
  String get categoriaSelecionada => _categoriaSelecionada;

  bool _carregando = false;
  @override
  bool get carregando => _carregando;

  String? _erro;
  @override
  String? get erro => _erro;

  bool _salvando = false;
  @override
  bool get salvando => _salvando;

  @override
  Future<void> carregarAnimais() => _executarComCarregando(() async {
    await _buscarPrimeiraPagina(_categoriaSelecionada);
    _aoAtualizarAnimais?.call(_animais);
  }, _erroCarregarAnimais);

  @override
  Future<void> filtrarPorCategoria(String categoria) {
    _categoriaSelecionada = categoria;
    _analytics.logFiltroCategoriaUsado(categoria: categoria);
    return _executarComCarregando(
      () => _buscarPrimeiraPagina(categoria),
      _erroFiltrarCategoria,
    );
  }

  Future<void> _buscarPrimeiraPagina(String categoria) async {
    final geracao = ++_geracao;
    final repo = _repository;
    if (repo is AnimalPaginadoRepository) {
      final pagina = await (repo as AnimalPaginadoRepository).buscarPagina(categoria: categoria == categoriaTodos ? null : categoria);
      if (geracao != _geracao) return;
      _animais = pagina.animais;
      _cursor = pagina.cursor;
      _temMais = pagina.temMais;
    } else {
      final animais = categoria == categoriaTodos ? await repo.buscarAnimais() : await repo.buscarPorCategoria(categoria);
      if (geracao != _geracao) return;
      _animais = animais;
      _cursor = null;
      _temMais = false;
    }
  }

  Future<void> carregarMais() async {
    final repo = _repository;
    if (repo is! AnimalPaginadoRepository || _carregando || _carregandoMais || !_temMais) return;
    final geracao = _geracao;
    _carregandoMais = true;
    notifyListeners();
    try {
      final pagina = await (repo as AnimalPaginadoRepository).buscarPagina(categoria: _categoriaSelecionada == categoriaTodos ? null : _categoriaSelecionada, cursor: _cursor);
      if (geracao != _geracao) return;
      final ids = _animais.map((a) => a.id).toSet();
      _animais = [..._animais, ...pagina.animais.where((a) => !ids.contains(a.id))];
      _cursor = pagina.cursor;
      _temMais = pagina.temMais;
      _erro = null;
    } catch (_) {
      _erro = _erroCarregarAnimais;
    } finally {
      _carregandoMais = false;
      notifyListeners();
    }
  }

  @override
  String gerarNovoId() => _repository.gerarNovoId();

  @override
  Future<bool> cadastrarAnimal(PetModel animal, {File? arquivoFoto}) async {
    if (adotaApiPython && arquivoFoto != null) {
      try {
        return await salvarComFotos(animal, [await arquivoFoto.readAsBytes()]);
      } on FileSystemException {
        _erro = _erroCadastrarAnimal;
        notifyListeners();
        return false;
      }
    }
    _salvando = true;
    notifyListeners();
    try {
      final animalParaSalvar = arquivoFoto != null
          ? await _prepararComFoto(animal, arquivoFoto)
          : animal;

      await _repository.cadastrarAnimal(animalParaSalvar);
      await carregarAnimais();
      await _analytics.logPetCadastrado(especie: animalParaSalvar.especie);
      _erro = null;
      return true;
    } catch (e) {
      _erro = _erroCadastrarAnimal;
      notifyListeners();
      return false;
    } finally {
      _salvando = false;
      notifyListeners();
    }
  }

  Future<bool> salvarComFotos(PetModel animal, List<Uint8List> fotos, {bool atualizar = false}) async {
    if (_salvando) return false;
    _salvando = true;
    notifyListeners();
    FotosEnviadas? enviadas;
    var persistido = false;
    try {
      final id = animal.id.isNotEmpty ? animal.id : _repository.gerarNovoId();
      var pet = animal.copyWith(id: id);
      if (fotos.isNotEmpty) {
        enviadas = await ArmazenamentoFotosService().salvar(uid: animal.anuncianteId, pasta: 'pets/${animal.anuncianteId}/$id', fotos: fotos);
        pet = pet.copyWith(fotoUrl: enviadas.urls.first, fotos: enviadas.urls, fotoBase64: '', fotosBase64: []);
      } else if (!atualizar) {
        throw ArgumentError('Adicione uma foto.');
      }
      if (atualizar) {
        await _repository.atualizarAnimal(pet);
      } else {
        await _repository.cadastrarAnimal(pet);
      }
      persistido = true;
      await carregarAnimais();
      if (!atualizar) {
        try { await _analytics.logPetCadastrado(especie: pet.especie); } catch (_) {}
      }
      _erro = null;
      return true;
    } catch (_) {
      if (!persistido) await enviadas?.limpar();
      _erro = atualizar ? 'Não foi possível atualizar o animal.' : _erroCadastrarAnimal;
      return false;
    } finally {
      _salvando = false;
      notifyListeners();
    }
  }

  Future<PetModel> _prepararComFoto(PetModel animal, File arquivoFoto) async {
    final petId = animal.id.isNotEmpty ? animal.id : _repository.gerarNovoId();
    final resultado = await EstrategiaArmazenamentoFotoHelper.salvarComFallback(
      _estrategiaFoto,
      arquivoFoto,
      petId,
      fallback: ArmazenamentoBase64(),
      pasta: 'pets',
    );
    return animal.copyWith(
      id: petId,
      fotoUrl: resultado.url ?? '',
      fotoBase64: resultado.base64 ?? '',
    );
  }

  Future<void> _executarComCarregando(
    Future<void> Function() acao,
    String mensagemErro,
  ) async {
    _setCarregando(true);
    try {
      await acao();
      _erro = null;
    } catch (e) {
      _erro = mensagemErro;
    } finally {
      _setCarregando(false);
    }
  }

  void _setCarregando(bool valor) {
    _carregando = valor;
    notifyListeners();
  }
}
