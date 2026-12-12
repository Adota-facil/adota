import 'package:adota_facil/models/repositories/auth_contract.dart';
import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_controller_foto_test.dart' show FakeAuthRepository, FakeUsuarioRepository;

class _SessaoFake extends FakeAuthRepository {
  String? _uid;
  String? falha;

  @override
  String? get uidAtual => _uid;

  @override
  Future<String> cadastrar({required String email, required String senha}) async {
    if (falha != null) throw FalhaAutenticacao(code: falha!);
    return _uid = 'uid-123';
  }

  @override
  Future<String> login({required String email, required String senha}) async {
    if (falha != null) throw FalhaAutenticacao(code: falha!);
    return _uid = 'uid-123';
  }

  @override
  Future<void> logout() async {
    _uid = null;
  }
}

void main() {
  test('cadastro cria perfil e login e logout atualizam a sessao', () async {
    final sessao = _SessaoFake();
    final usuarios = FakeUsuarioRepository();
    final auth = AuthController(sessao, usuarios);
    addTearDown(auth.dispose);
    expect(auth.logado, isFalse);
    expect(await auth.cadastrar(
      nome: 'Pessoa teste', email: 'pessoa@example.test',
      senha: 'senha-ficticia', tipo: 'adotante',
    ), isTrue);
    expect(auth.usuarioId, 'uid-123');
    expect(usuarios.salvo?.email, 'pessoa@example.test');
    expect(auth.carregando, isFalse);
    await auth.logout();
    expect(auth.logado, isFalse);
    expect(await auth.login(email: 'pessoa@example.test', senha: 'senha-ficticia'), isTrue);
    expect(auth.logado, isTrue);
    await auth.logout();
    expect(auth.logado, isFalse);
  });

  test('credenciais invalidas nao iniciam sessao e permitem nova tentativa', () async {
    final sessao = _SessaoFake()..falha = 'invalid-credential';
    final auth = AuthController(sessao, FakeUsuarioRepository());
    addTearDown(auth.dispose);
    expect(await auth.login(email: 'pessoa@example.test', senha: 'invalida'), isFalse);
    expect(auth.logado, isFalse);
    expect(auth.carregando, isFalse);
    expect(auth.erro, 'E-mail ou senha incorretos.');
    sessao.falha = null;
    expect(await auth.login(email: 'pessoa@example.test', senha: 'senha-ficticia'), isTrue);
    expect(auth.erro, isNull);
  });
}
