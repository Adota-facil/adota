import 'dart:async';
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

class _NotificacaoPushListenerState extends State<NotificacaoPushListener> {
  StreamSubscription<RemoteMessage>? _aberturas;
  String? _aberto;

  @override
  void initState() {
    super.initState();
    if (!PushService().disponivel) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _iniciar();
    });
  }

  Future<void> _iniciar() async {
    _aberturas = FirebaseMessaging.onMessageOpenedApp.listen(_abrir, onError: (Object _) {});
    try {
      final inicial = await FirebaseMessaging.instance.getInitialMessage();
      if (inicial != null && mounted) await _abrir(inicial);
    } catch (_) {
      // A falha no serviço de notificações não deve impedir a abertura do app.
    }
  }

  Future<void> _abrir(RemoteMessage mensagem) async {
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
    _aberturas?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
