import 'dart:async';
import 'package:adota_facil/services/chat_push_service.dart';
import 'package:adota_facil/view/pages/conversas_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/services/push_service.dart';
import 'package:adota_facil/view/pages/pet_notificacao_view.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

class NotificacaoPushListener extends StatefulWidget {
  final Widget child;
  final AnimalReader? repositorio;
  const NotificacaoPushListener({super.key, required this.child, this.repositorio});

  @override
  State<NotificacaoPushListener> createState() => _NotificacaoPushListenerState();
}

class _NotificacaoPushListenerState extends State<NotificacaoPushListener> with WidgetsBindingObserver {
  StreamSubscription<RemoteMessage>? _aberturas;
  StreamSubscription<RemoteMessage>? _mensagens;
  StreamSubscription<String>? _tokens;
  StreamSubscription<User?>? _contas;
  String? _aberto;

  @override
  void initState() {
    super.initState();
    if (!PushService().disponivel) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _iniciar();
    });
  }

  Future<void> _iniciar() async {
    _contas = FirebaseAuth.instance.authStateChanges().listen((_) => _sincronizar());
    _tokens = FirebaseMessaging.instance.onTokenRefresh.listen((_) => _sincronizar());
    _mensagens = FirebaseMessaging.onMessage.listen((mensagem) async {
      if (mensagem.data['tipo'] != 'chat' || !await _chatAtivo() || !mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: const Text('Você tem uma nova mensagem.'),
        action: SnackBarAction(label: 'Abrir', onPressed: () => _abrir(mensagem)),
      ));
    }, onError: (Object _) {});
    _aberturas = FirebaseMessaging.onMessageOpenedApp.listen(_abrir, onError: (Object _) {});
    try {
      final inicial = await FirebaseMessaging.instance.getInitialMessage();
      if (inicial != null && mounted) await _abrir(inicial);
    } catch (_) {
      // A falha no serviço de notificações não deve impedir a abertura do app.
    }
  }

  Future<void> _sincronizar() async {
    try { await ChatPushService.instance.sincronizar(); } catch (_) {}
  }

  Future<bool> _chatAtivo() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null && await ChatPushService.instance.ativo(uid)
        && FirebaseAuth.instance.currentUser?.uid == uid;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && PushService().disponivel) _sincronizar();
  }

  Future<void> _abrir(RemoteMessage mensagem) async {
    if (mensagem.data['tipo'] == 'chat') {
      if (!await _chatAtivo() || !mounted || _aberto != null) return;
      _aberto = 'chat';
      try {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConversasView()));
      } finally { _aberto = null; }
      return;
    }
    final id = idPetNotificacao(mensagem.data);
    if (id == null || !mounted || _aberto != null) return;
    _aberto = id;
    try {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
        PetNotificacaoView(animalId: id, repositorio: widget.repositorio)));
    } finally {
      _aberto = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _contas?.cancel();
    _tokens?.cancel();
    _mensagens?.cancel();
    _aberturas?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
