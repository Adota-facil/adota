import 'package:adota_facil/models/repositories/perfil_anunciante_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:adota_facil/models/pet_model.dart';

class PerfilPetController extends ChangeNotifier {
  final PerfilAnuncianteReader _perfis;
  final AvaliacaoRepository _avaliacoes;

  PerfilPetController({PerfilAnuncianteReader? perfis, AvaliacaoRepository? avaliacoes})
      : _perfis = perfis ?? PerfilAnuncianteFirebase(),
        _avaliacoes = avaliacoes ?? AvaliacaoFirebaseRepository();

  String nomeAnunciante = '';
  String? fotoAnunciante;
  bool carregandoAnunciante = true;
  bool abrindoContato = false;
  bool _encerrado = false;

  void definirAbrindoContato(bool valor) {
    if (_encerrado) return;
    abrindoContato = valor;
    notifyListeners();
  }

  @override
  void dispose() {
    _encerrado = true;
    super.dispose();
  }

  int quantidadeAvaliacoes = 0;
  double mediaAvaliacao = 0.0;

  Future<void> carregarDadosAnunciante(PetModel pet) async {
    if (pet.usuarioNome.isNotEmpty) {
      nomeAnunciante = pet.usuarioNome;
    }

    try {
      final dados = await _perfis.perfilProprio(pet.anuncianteId);
      if (dados != null) {
        if (nomeAnunciante.isEmpty || nomeAnunciante == 'Protetor Independente') {
          nomeAnunciante = dados['nome'] ?? dados['name'] ?? dados['nomeCompleto'] ?? 'Protetor Independente';
        }
        fotoAnunciante = dados['fotoUrl'];
      }
    } catch (_) {}
    if (nomeAnunciante.isEmpty) nomeAnunciante = 'Protetor Independente';

    if (pet.anuncianteId.isNotEmpty) await _recalcularMediaAvaliacoes(pet.anuncianteId);
    carregandoAnunciante = false;
    if (!_encerrado) notifyListeners();
  }

  Future<void> _recalcularMediaAvaliacoes(String anuncianteId) async {
    try {
      final notas = await _avaliacoes.notas(anuncianteId);
      quantidadeAvaliacoes = notas.length;
      mediaAvaliacao = notas.isEmpty ? 0.0 : notas.reduce((a, b) => a + b) / notas.length;
    } catch (e) {
      quantidadeAvaliacoes = 0;
      mediaAvaliacao = 0.0;
    }
  }

  Future<bool> avaliarAnunciante({
    required String anuncianteId,
    required String avaliadorId,
    required double nota,
    required String comentario,
  }) async {
    if (avaliadorId == 'anônimo' || avaliadorId == anuncianteId || nota < 1 || nota > 5 || comentario.length > 500) return false;
    try {
      await _avaliacoes.registrar(anuncianteId: anuncianteId, avaliadorId: avaliadorId, nota: nota, comentario: comentario);

      await _recalcularMediaAvaliacoes(anuncianteId);

      if (!_encerrado) notifyListeners();

      return true;
    } catch (e) {
      return false;
    }
  }
}
