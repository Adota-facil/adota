import 'dart:io';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/estrategia_armazenamento_foto.dart';

abstract class PreparacaoFotoAnimal {
  Future<PetModel> prepararComFoto(PetModel animal, File arquivoFoto);
}

class PreparacaoFotoAnimalService implements PreparacaoFotoAnimal {
  final AnimalWriter _writer;
  final EstrategiaArmazenamentoFoto _estrategiaFoto;
  final EstrategiaArmazenamentoFoto _fallback;

  PreparacaoFotoAnimalService(this._writer, this._estrategiaFoto, this._fallback);

  @override
  Future<PetModel> prepararComFoto(PetModel animal, File arquivoFoto) async {
    final petId = animal.id.isNotEmpty ? animal.id : _writer.gerarNovoId();
    final resultado = await EstrategiaArmazenamentoFotoHelper.salvarComFallback(
      _estrategiaFoto,
      arquivoFoto,
      petId,
      fallback: _fallback,
      pasta: 'pets',
    );
    return animal.copyWith(
      id: petId,
      fotoUrl: resultado.url ?? '',
      fotoBase64: resultado.base64 ?? '',
    );
  }

}
