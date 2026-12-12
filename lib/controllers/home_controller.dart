import 'dart:io';
import 'package:adota_facil/controllers/cadastro_animal_controller.dart';
import 'dart:typed_data';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/cache_catalogo.dart';
import 'package:adota_facil/services/armazenamento_fotos_service.dart';
import 'package:adota_facil/controllers/home_controller_interfaces.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:adota_facil/services/estrategia_armazenamento_foto.dart';
import 'package:adota_facil/services/preparacao_foto_animal.dart';
import 'package:flutter/material.dart';

class HomeController extends ChangeNotifier
    implements ListaAnimaisController, CadastroAnimalController {
  static const String categoriaTodos = 'Todos';

  static const String _erroCarregarAnimais =
      'Não foi possível carregar os animais.';
  static const String _erroFiltrarCategoria =
      'Não foi possível carregar os animais dessa categoria.';

  final AnimalRepository _repository;
  late final CadastroAnimalOperacoes _cadastro;
  final AnalyticsService _analytics;
  final CacheCatalogo? cache;

  final void Function(List<PetModel>)? _aoAtualizarAnimais;

  HomeController(
    this._repository,
    EstrategiaArmazenamentoFoto estrategiaFoto,
    this._analytics, {
    this._aoAtualizarAnimais,
    this.cache,
    PreparacaoFotoAnimal? preparacaoFoto,
    EnvioFotosAnimal? envioFotos,
  }) {
    _cadastro = CadastroAnimalOperacoes(_repository,
      preparacaoFoto ?? PreparacaoFotoAnimalService(_repository, estrategiaFoto, ArmazenamentoBase64()),
      envioFotos ?? ArmazenamentoFotosService(), _analytics, () async {
        await cache?.limpar();
        await carregarAnimais();
      }, usarEnvioMultiplo: adotaApiPython);
    _cadastro.addListener(_aoMudarCadastro);
  }

  List<PetModel> _animais = [];
  Object? _cursor;
  bool _temMais = false;
  bool _carregandoMais = false;
  int _geracao = 0;
  bool _encerrado = false;
  bool _exibindoCache = false;
  bool get exibindoCache => _exibindoCache;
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

  @override
  bool get salvando => _cadastro.salvando;

  Future<void> invalidarCatalogo() async {
    if (_encerrado) return;
    _animais = [];
    _exibindoCache = false;
    _aoAtualizarAnimais?.call(const []);
    await carregarAnimais();
  }

  @override
  Future<void> carregarAnimais() =>
      _buscarPrimeiraPagina(_categoriaSelecionada, _erroCarregarAnimais);

  @override
  Future<void> filtrarPorCategoria(String categoria) {
    if (_categoriaSelecionada != categoria) {
      _animais = [];
      _exibindoCache = false;
      _categoriaSelecionada = categoria;
    }
    _analytics.logFiltroCategoriaUsado(categoria: categoria);
    return _buscarPrimeiraPagina(categoria, _erroFiltrarCategoria);
  }

  Future<void> _buscarPrimeiraPagina(String categoria, String mensagemErro) async {
    if (_encerrado) return;
    final geracao = ++_geracao;
    _carregando = true;
    _carregandoMais = false;
    _temMais = false;
    _cursor = null;
    _erro = null;
    if (_animais.isNotEmpty) _exibindoCache = true;
    notifyListeners();
    try {
      if (_animais.isEmpty && cache != null) {
        final salvos = await cache!.ler(categoria);
        if (_encerrado || geracao != _geracao) return;
        if (salvos != null && salvos.isNotEmpty) {
          _animais = salvos.where((pet) => !pet.adotado).toList();
          _exibindoCache = true;
          notifyListeners();
        }
      }
      final repo = _repository;
      final PaginaAnimais pagina;
      if (repo is AnimalPaginadoRepository) {
        pagina = await (repo as AnimalPaginadoRepository).buscarPagina(
          categoria: categoria == categoriaTodos ? null : categoria,
        );
      } else {
        final animais = categoria == categoriaTodos
            ? await repo.buscarAnimais()
            : await repo.buscarPorCategoria(categoria);
        pagina = PaginaAnimais(animais, null, false);
      }
      if (_encerrado || geracao != _geracao) return;
      _animais = pagina.animais.where((pet) => !pet.adotado).toList();
      _cursor = pagina.cursor;
      _temMais = pagina.temMais;
      _exibindoCache = false;
      _carregando = false;
      if (categoria == categoriaTodos) _aoAtualizarAnimais?.call(_animais);
      notifyListeners();
      await cache?.salvar(categoria, pagina.animais);
    } catch (_) {
      if (_encerrado || geracao != _geracao) return;
      _erro = mensagemErro;
      _exibindoCache = _animais.isNotEmpty;
    } finally {
      if (!_encerrado && geracao == _geracao) {
        _carregando = false;
        notifyListeners();
      }
    }
  }

  Future<void> carregarMais() async {
    final repo = _repository;
    if (_encerrado || repo is! AnimalPaginadoRepository || _carregando || _carregandoMais || !_temMais || _exibindoCache) return;
    final geracao = _geracao;
    _carregandoMais = true;
    notifyListeners();
    try {
      final pagina = await (repo as AnimalPaginadoRepository).buscarPagina(categoria: _categoriaSelecionada == categoriaTodos ? null : _categoriaSelecionada, cursor: _cursor);
      if (_encerrado || geracao != _geracao) return;
      final ids = _animais.map((a) => a.id).toSet();
      _animais = [..._animais, ...pagina.animais.where((a) => !a.adotado && !ids.contains(a.id))];
      _cursor = pagina.cursor;
      _temMais = pagina.temMais;
      _erro = null;
    } catch (_) {
      if (!_encerrado && geracao == _geracao) _erro = _erroCarregarAnimais;
    } finally {
      if (!_encerrado && geracao == _geracao) {
        _carregandoMais = false;
        notifyListeners();
      }
    }
  }

  @override
  String gerarNovoId() => _cadastro.gerarNovoId();

  @override
  Future<bool> cadastrarAnimal(PetModel animal, {File? arquivoFoto}) =>
      _cadastro.cadastrarAnimal(animal, arquivoFoto: arquivoFoto);

  Future<bool> salvarComFotos(PetModel animal, List<Uint8List> fotos, {bool atualizar = false}) =>
      _cadastro.salvarComFotos(animal, fotos, atualizar: atualizar);

  void _aoMudarCadastro() {
    _erro = _cadastro.erro;
    if (!_encerrado) notifyListeners();
  }

  @override
  void dispose() {
    _encerrado = true;
    _geracao++;
    _cadastro.removeListener(_aoMudarCadastro);
    _cadastro.dispose();
    super.dispose();
  }
}
