import 'package:adota_facil/main.dart';
import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/armazenamento_base64.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_controller_foto_test.dart' show FakeUsuarioRepository;
import 'package:adota_facil/models/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthVisitante implements AuthRepository {
  @override
  String? get uidAtual => null;
  @override
  Stream<String?> get mudancasDeUsuario => Stream.value(null);
  @override
  Future<String> cadastrar({required String email,required String senha}) async => throw UnsupportedError('Teste visitante');
  @override
  Future<String> login({required String email,required String senha}) async => throw UnsupportedError('Teste visitante');
  @override
  Future<UserCredential> loginComGoogle() async => throw UnsupportedError('Teste visitante');
  @override
  Future<void> alterarSenha({required String senhaAtual,required String novaSenha}) async {}
  @override
  Future<void> recuperarSenha({required String email}) async {}
  @override
  Future<void> logout() async {}
  @override
  Future<void> excluirConta({required String senha}) async {}
}
class CatalogoVazio implements AnimalRepository {
  @override
  Future<List<PetModel>> buscarAnimais() async => [];
  @override
  Future<List<PetModel>> buscarPorCategoria(String categoria) async => [];
  @override
  Future<List<PetModel>> buscarPorAnunciante(String anuncianteId) async => [];
  @override
  Future<PetModel> buscarPorId(String id) async => throw StateError('Não encontrado');
  @override
  Future<void> cadastrarAnimal(PetModel animal) async {}
  @override
  Future<void> atualizarAnimal(PetModel animal) async {}
  @override
  Future<void> marcarComoAdotado(String id,bool adotado) async {}
  @override
  Future<void> excluirAnimal(String id) async {}
  @override
  String gerarNovoId() => 'teste';
}
class AnalyticsTeste implements AnalyticsService {
  @override
  Future<void> logPetCadastrado({required String especie}) async {}
  @override
  Future<void> logFiltroCategoriaUsado({required String categoria}) async {}
  @override
  Future<void> logTelaVisualizada({required String nomeTela}) async {}
}
void main() {
  for (final largura in [320.0, 430.0, 600.0]) {
    testWidgets('visitante abre o app sem estouro em ${largura.toInt()} px', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(Size(largura, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MyApp(
        animais: CatalogoVazio(),
        autenticacao: AuthVisitante(),
        usuarios: FakeUsuarioRepository(),
        analytics: AnalyticsTeste(),
        armazenamento: ArmazenamentoBase64(),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(MyApp), findsOneWidget);
      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.text('Adote agora'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, timeout: const Timeout(Duration(seconds: 30)));
  }
}
