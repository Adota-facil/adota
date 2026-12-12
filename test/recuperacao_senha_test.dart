import 'package:adota_facil/models/repositories/auth_contract.dart';
import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/view/pages/login_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'auth_controller_foto_test.dart';

class _AuthRecuperacao extends FakeAuthRepository {
  final emails = <String>[];
  String? falha;

  @override
  Future<void> recuperarSenha({required String email}) async {
    emails.add(email);
    if (falha != null) throw FalhaAutenticacao(code: falha!);
  }
}

void main() {
  test('recuperação normaliza e valida e-mail', () async {
    final repo = _AuthRecuperacao();
    final controller = AuthController(repo, FakeUsuarioRepository());
    addTearDown(controller.dispose);
    expect(await controller.recuperarSenha(email: ' inválido '), isFalse);
    expect(repo.emails, isEmpty);
    expect(await controller.recuperarSenha(email: ' teste@example.com '), isTrue);
    expect(repo.emails, ['teste@example.com']);
    expect(controller.carregando, isFalse);
    expect(controller.erro, isNull);
  });

  test('recuperação não revela conta inexistente ou desativada', () async {
    final repo = _AuthRecuperacao();
    final controller = AuthController(repo, FakeUsuarioRepository());
    addTearDown(controller.dispose);
    for (final codigo in ['user-not-found', 'user-disabled']) {
      repo.falha = codigo;
      expect(await controller.recuperarSenha(email: 'teste@example.com'), isTrue);
      expect(controller.erro, isNull);
      expect(controller.carregando, isFalse);
    }
  });

  test('recuperação informa falha de rede ou limite de tentativas', () async {
    final repo = _AuthRecuperacao();
    final controller = AuthController(repo, FakeUsuarioRepository());
    addTearDown(controller.dispose);
    for (final codigo in ['network-request-failed', 'too-many-requests']) {
      repo.falha = codigo;
      expect(await controller.recuperarSenha(email: 'teste@example.com'), isFalse);
      expect(controller.erro, isNotEmpty);
      expect(controller.carregando, isFalse);
    }
  });

  testWidgets('login permite recuperação sem preencher a senha', (tester) async {
    final repo = _AuthRecuperacao();
    final controller = AuthController(repo, FakeUsuarioRepository());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(home: LoginView()),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'teste@example.com');
    await tester.tap(find.text('Esqueci minha senha'));
    await tester.pumpAndSettle();
    final dialogo = find.byType(AlertDialog);
    expect(dialogo, findsOneWidget);
    final campo = find.descendant(of: dialogo, matching: find.byType(TextFormField));
    expect(tester.widget<TextFormField>(campo).controller!.text, 'teste@example.com');
    await tester.enterText(campo, 'invalido');
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(find.text('Informe um e-mail válido.'), findsOneWidget);
    expect(repo.emails, isEmpty);
    await tester.enterText(campo, 'teste@example.com');
    await tester.tap(find.text('Enviar link'));
    await tester.pumpAndSettle();
    expect(repo.emails, ['teste@example.com']);
    expect(find.textContaining('Se houver uma conta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
