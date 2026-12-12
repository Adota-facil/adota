import 'dart:typed_data';
import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/models/repositories/edicao_perfil_repository.dart';
import 'package:flutter/foundation.dart';

class PerfilUsuarioController extends ChangeNotifier {
  final AuthController _authController;
  final FotoPerfilWriter _usuarioRepository;
  PerfilUsuarioController(this._authController, this._usuarioRepository);

  bool _carregandoFoto = false;
  bool _encerrado = false;
  bool get carregandoFoto => _carregandoFoto;
  String? get usuarioId => _authController.usuarioId;

  Future<bool> salvarFotoPerfil(String uid, Uint8List bytes) async {
    if (_encerrado || _carregandoFoto || usuarioId != uid) return false;
    _carregandoFoto = true;
    notifyListeners();
    try {
      await _usuarioRepository.salvarFoto(uid, bytes);
      return true;
    } catch (_) {
      return false;
    } finally {
      _carregandoFoto = false;
      if (!_encerrado) notifyListeners();
    }
  }

  Future<void> sairDaConta() => _authController.logout();

  @override
  void dispose() {
    _encerrado = true;
    super.dispose();
  }
}
