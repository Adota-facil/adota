import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/controllers/notificacao_controller.dart';
import 'package:adota_facil/firebase_options.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/auth_repository.dart';
import 'package:adota_facil/models/repositories/usuario_repository.dart';
import 'package:adota_facil/services/armazenamento_firebase_storage.dart';
import 'package:adota_facil/services/firebase_analytics_service.dart';
import 'package:adota_facil/services/analytics_service.dart';
import 'package:adota_facil/services/estrategia_armazenamento_foto.dart';
import 'package:adota_facil/view/widgets/base_page_widget.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  final AnimalRepository? animais;
  final AuthRepository? autenticacao;
  final UsuarioRepository? usuarios;
  final AnalyticsService? analytics;
  final EstrategiaArmazenamentoFoto? armazenamento;

  const MyApp({super.key, this.animais, this.autenticacao, this.usuarios, this.analytics, this.armazenamento});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => NotificacaoController()),
        ChangeNotifierProvider(
          create: (context) => HomeController(
            animais ?? AnimalRepositoryImpl(),
            armazenamento ?? ArmazenamentoFirebaseStorage(),
            analytics ?? FirebaseAnalyticsService(),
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
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: BasePageView(),
      ),
    );
  }
}