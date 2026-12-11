import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/armazenamento_fotos_service.dart';
import 'package:adota_facil/services/preparacao_foto_animal.dart';

class CadastroAnimalOperacoes extends ChangeNotifier {
  static const _erroCadastrarAnimal = 'Não foi possível cadastrar o animal.';
  final AnimalWriter _writer;
  final PreparacaoFotoAnimal _preparacaoFoto;
  final EnvioFotosAnimal _envioFotos;
  final AnalyticsService _analytics;
  final Future<void> Function() _aposSalvar;
  final bool _usarEnvioMultiplo;
  CadastroAnimalOperacoes(this._writer, this._preparacaoFoto, this._envioFotos, this._analytics, this._aposSalvar, {required bool usarEnvioMultiplo}) : _usarEnvioMultiplo = usarEnvioMultiplo;
  bool _salvando = false;
  bool get salvando => _salvando;
  String? _erro;
  String? get erro => _erro;
  bool _encerrado = false;
  @override
  void notifyListeners() {
    if (!_encerrado) super.notifyListeners();
  }
  @override
  void dispose() {
    _encerrado = true;
    super.dispose();
  }

  String gerarNovoId() => _writer.gerarNovoId();

  Future<bool> cadastrarAnimal(PetModel animal, {File? arquivoFoto}) async {
    if (_usarEnvioMultiplo && arquivoFoto != null) {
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
          ? await _preparacaoFoto.prepararComFoto(animal, arquivoFoto)
          : animal;

      await _writer.cadastrarAnimal(animalParaSalvar);
      await _aposSalvar();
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
      final id = animal.id.isNotEmpty ? animal.id : _writer.gerarNovoId();
      var pet = animal.copyWith(id: id);
      if (fotos.isNotEmpty) {
        enviadas = await _envioFotos.salvar(uid: animal.anuncianteId, pasta: 'pets/${animal.anuncianteId}/$id', fotos: fotos);
        pet = pet.copyWith(fotoUrl: enviadas.urls.first, fotos: enviadas.urls, fotoBase64: '', fotosBase64: []);
      } else if (!atualizar) {
        throw ArgumentError('Adicione uma foto.');
      }
      if (atualizar) {
        await _writer.atualizarAnimal(pet);
      } else {
        await _writer.cadastrarAnimal(pet);
      }
      persistido = true;
      await _aposSalvar();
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

}
