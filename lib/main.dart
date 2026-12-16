import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/controllers/notificacao_controller.dart';
import 'package:adota_facil/firebase_options.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:adota_facil/models/repositories/auth_repository.dart';
import 'package:adota_facil/models/repositories/usuario_repository.dart';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:adota_facil/services/cache_catalogo.dart';
import 'package:adota_facil/services/armazenamento_firebase_storage.dart';
import 'package:adota_facil/services/firebase_analytics_service.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/estrategia_armazenamento_foto.dart';
import 'package:adota_facil/view/widgets/base_page_widget.dart';
import 'package:adota_facil/view/widgets/notificacao_push_listener.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (adotaEmuladores) {
    if (!kDebugMode || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError('O ambiente de teste exige um build debug no Android.');
    }
    final app = await Firebase.initializeApp();
    if (app.options.projectId != adotaProjetoEmulado) {
      throw StateError('O APK de teste precisa usar a configuração Firebase de demonstração.');
    }
    await FirebaseAuth.instance.useAuthEmulator(adotaHostEmuladores, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(adotaHostEmuladores, 8080);
    if (!adotaApiPython) {
      await FirebaseStorage.instance.useStorageEmulator(adotaHostEmuladores, 9199);
    }
  } else {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  runApp(const MyApp(ativarAberturaPush: true));
}

class MyApp extends StatelessWidget {
  final AnimalRepository? animais;
  final PesquisaAnimalRepository? pesquisa;
  final bool ativarAberturaPush;
  final AuthRepository? autenticacao;
  final UsuarioRepository? usuarios;
  final AnalyticsService? analytics;
  final EstrategiaArmazenamentoFoto? armazenamento;

  const MyApp({super.key, this.animais, this.pesquisa, this.autenticacao, this.usuarios, this.analytics, this.armazenamento, this.ativarAberturaPush = false});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => NotificacaoController()),
        ChangeNotifierProvider(
          lazy: false,
          create: (context) => HomeController(
            animais ?? repositorioDeAnimais(),
            armazenamento ?? ArmazenamentoFirebaseStorage(),
            analytics ?? FirebaseAnalyticsService(),
            cache: animais == null ? CacheCatalogo.padrao() : null,
            aoAtualizarAnimais:
                context.read<NotificacaoController>().atualizarPets,
          )..carregarAnimais(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthController(
            autenticacao ?? AuthRepositoryImpl(),
            usuarios ?? UsuarioRepositoryImpl(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Adota Fácil',
        debugShowCheckedModeBanner: false,
        home: ativarAberturaPush
            ? NotificacaoPushListener(repositorio: animais, child: BasePageView(pesquisa: pesquisa))
            : BasePageView(pesquisa: pesquisa),
      ),
    );
  }
}