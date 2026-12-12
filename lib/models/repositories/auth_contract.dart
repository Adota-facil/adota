class FalhaAutenticacao implements Exception {
  final String code;
  const FalhaAutenticacao({required this.code});
}

class UsuarioAutenticado {
  final String uid;
  final String? displayName, email, photoURL;
  const UsuarioAutenticado({required this.uid, this.displayName, this.email, this.photoURL});
}

abstract class AuthRepository {
  String? get uidAtual;
  Stream<String?> get mudancasDeUsuario;
  Future<String> cadastrar({required String email, required String senha});
  Future<String> login({required String email, required String senha});
  Future<UsuarioAutenticado?> loginComGoogle();
  Future<void> alterarSenha({
    required String senhaAtual,
    required String novaSenha,
  });
  Future<void> recuperarSenha({required String email});
  Future<void> logout();
  Future<void> excluirConta({required String senha});
}

