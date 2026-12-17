import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/chat_push_service.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_contract.dart';
export 'auth_contract.dart';

class AuthRepositoryImpl implements AuthRepository {
  final _operacoes = _FirebaseAuthOperacoes();

  Future<T> _executar<T>(Future<T> Function() operacao) async {
    try {
      return await operacao();
    } on FirebaseAuthException catch (e) {
      throw FalhaAutenticacao(code: e.code);
    }
  }

  @override
  String? get uidAtual => _operacoes.uidAtual;
  @override
  Stream<String?> get mudancasDeUsuario => _operacoes.mudancasDeUsuario;
  @override
  Future<String> cadastrar({required String email, required String senha}) =>
      _executar(() => _operacoes.cadastrar(email: email, senha: senha));
  @override
  Future<String> login({required String email, required String senha}) =>
      _executar(() => _operacoes.login(email: email, senha: senha));
  @override
  Future<UsuarioAutenticado?> loginComGoogle() => _executar(() async {
    final usuario = (await _operacoes.loginComGoogle()).user;
    return usuario == null ? null : UsuarioAutenticado(uid: usuario.uid,
      displayName: usuario.displayName, email: usuario.email, photoURL: usuario.photoURL);
  });
  @override
  Future<void> alterarSenha({required String senhaAtual, required String novaSenha}) =>
      _executar(() => _operacoes.alterarSenha(senhaAtual: senhaAtual, novaSenha: novaSenha));
  @override
  Future<void> recuperarSenha({required String email}) =>
      _executar(() => _operacoes.recuperarSenha(email: email));
  @override
  Future<void> logout() => _executar(_operacoes.logout);
  @override
  Future<void> excluirConta({required String senha}) =>
      _executar(() => _operacoes.excluirConta(senha: senha));
}

class _FirebaseAuthOperacoes {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get uidAtual => _auth.currentUser?.uid;

  Stream<String?> get mudancasDeUsuario =>
      _auth.authStateChanges().map((usuario) => usuario?.uid);

  Future<String> cadastrar({
    required String email,
    required String senha,
  }) async {
    final credencial = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: senha,
    );
    return credencial.user!.uid;
  }

  Future<String> login({required String email, required String senha}) async {
    final credencial = await _auth.signInWithEmailAndPassword(
      email: email,
      password: senha,
    );
    return credencial.user!.uid;
  }

  Future<UserCredential> loginComGoogle() async {
    if (adotaEmuladores) {
      throw FirebaseAuthException(code: 'operation-not-allowed');
    }
    final provedor = GoogleAuthProvider();
    if (kIsWeb) {
      return _auth.signInWithPopup(provedor);
    }

    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize();
    final contaGoogle = await googleSignIn.authenticate();
    final autenticacaoGoogle = contaGoogle.authentication;
    final credencial = GoogleAuthProvider.credential(
      idToken: autenticacaoGoogle.idToken,
    );
    return _auth.signInWithCredential(credencial);
  }

  Future<void> alterarSenha({
    required String senhaAtual,
    required String novaSenha,
  }) async {
    final usuario = _auth.currentUser;
    final email = usuario?.email;
    if (usuario == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(code: 'operation-not-allowed');
    }

    final credencial = EmailAuthProvider.credential(
      email: email,
      password: senhaAtual,
    );
    await usuario.reauthenticateWithCredential(credencial);
    await usuario.updatePassword(novaSenha);
  }

  Future<void> recuperarSenha({required String email}) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> logout() async {
    await ChatPushService.instance.antesDeSair();
    await _auth.signOut();
  }

  Future<void> excluirConta({required String senha}) async {
    final usuario = _auth.currentUser;
    final email = usuario?.email;
    if (usuario == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(code: 'operation-not-allowed');
    }

    if (usuario.providerData.any((p) => p.providerId == 'password')) {
      final credencial = EmailAuthProvider.credential(email: email, password: senha);
      await usuario.reauthenticateWithCredential(credencial);
    } else if (usuario.providerData.any((p) => p.providerId == 'google.com')) {
      if (kIsWeb) {
        await usuario.reauthenticateWithPopup(GoogleAuthProvider());
      } else {
        final google = GoogleSignIn.instance;
        await google.initialize();
        final conta = await google.authenticate();
        await usuario.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: conta.authentication.idToken));
      }
    } else {
      throw FirebaseAuthException(code: 'operation-not-allowed');
    }
    if (adotaApiPython) {
      await const AdotaApiService().solicitar(
        '/contas/excluir',
        metodo: 'POST',
        renovarToken: true,
      );
      await _auth.signOut();
    } else {
      await usuario.delete();
    }
  }
}