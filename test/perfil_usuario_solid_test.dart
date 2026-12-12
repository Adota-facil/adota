import 'dart:typed_data';
import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/controllers/perfil_usuario_controller.dart';
import 'package:adota_facil/models/repositories/edicao_perfil_repository.dart';
import 'package:adota_facil/models/repositories/auth_contract.dart';
import 'package:flutter_test/flutter_test.dart';
import 'auth_controller_foto_test.dart';

class FotoFake implements FotoPerfilWriter {
  String? uid;
  @override
  Future<void> salvarFoto(String uid, Uint8List bytes) async { this.uid = uid; }
}

class GoogleFake extends FakeAuthRepository {
  @override
  Future<UsuarioAutenticado?> loginComGoogle() async => const UsuarioAutenticado(uid: 'uid-123', displayName: 'Pessoa teste', email: 'teste@example.test');
}

void main() {
  test('login Google consome modelo independente do SDK', () async {
    final usuarios = FakeUsuarioRepository();
    final auth = AuthController(GoogleFake(), usuarios);
    addTearDown(auth.dispose);
    expect(await auth.loginComGoogle(), isTrue);
    expect(usuarios.salvo?.nome, 'Pessoa teste');
    expect(usuarios.salvo?.id, 'uid-123');
  });
  test('foto de perfil usa contrato independente e bloqueia outro titular', () async {
    final auth = AuthController(FakeAuthRepository(), FakeUsuarioRepository());
    final foto = FotoFake();
    final perfil = PerfilUsuarioController(auth, foto);
    addTearDown(auth.dispose);
    addTearDown(perfil.dispose);
    expect(await perfil.salvarFotoPerfil('outro', Uint8List(1)), isFalse);
    expect(foto.uid, isNull);
    expect(await perfil.salvarFotoPerfil('uid-123', Uint8List(1)), isTrue);
    expect(foto.uid, 'uid-123');
    expect(perfil.carregandoFoto, isFalse);
  });
}
