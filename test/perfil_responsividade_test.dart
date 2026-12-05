import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/models/repositories/edicao_perfil_repository.dart';
import 'package:adota_facil/models/usuario_model.dart';
import 'package:adota_facil/view/pages/editar_perfil_view.dart';
import 'package:adota_facil/view/pages/perfil_usuario_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'auth_controller_foto_test.dart' show FakeAuthRepository, FakeUsuarioRepository;

const _usuario = UsuarioModel(
  id: 'uid-123',
  nome: 'Nome completo de uma pessoa com nome extenso',
  email: 'endereco.extenso.para.teste.de.responsividade@example.test',
  telefone: '87999999999',
  tipo: 'anunciante',
  estado: 'PE',
  cidade: 'Cidade com nome bastante comprido',
);

class _PerfilFake extends FakeUsuarioRepository {
  @override
  Stream<UsuarioModel?> observarUsuario(String id) => Stream.value(_usuario);
}

class _EdicaoFake extends EdicaoPerfilRepository {
  String? nomeSalvo;
  String? uidSalvo;

  @override
  Future<void> salvar({
    required String uid, required String nome, required String telefone,
    required String estado, required String cidade, required String tipo,
    String? tipoAnunciante,
  }) async {
    nomeSalvo = nome;
    uidSalvo = uid;
  }
}

void main() {
  for (final largura in [320.0, 430.0]) {
    testWidgets('perfil com dados longos em ${largura.toInt()} px', (tester) async {
      await tester.binding.setSurfaceSize(Size(largura, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = _PerfilFake();
      final auth = AuthController(FakeAuthRepository(), repo);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            home: PerfilUsuarioView(repositorio: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(_usuario.email), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('edicao de perfil salva nome e ID do titular', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _EdicaoFake();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EditarPerfilView(usuario: _usuario, repositorio: repo),
        )),
        child: const Text('Abrir edição'),
      ))),
    ));
    await tester.tap(find.text('Abrir edição'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Nome atualizado');
    await tester.ensureVisible(find.text('Salvar alterações'));
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(repo.nomeSalvo, 'Nome atualizado');
    expect(repo.uidSalvo, _usuario.id);
    expect(tester.takeException(), isNull);
  });
}
