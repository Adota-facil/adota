import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushService {
  static const _chave = 'push_novos_animais';
  static const _topico = 'novos_animais';
  bool get disponivel => !adotaEmuladores && !kIsWeb && [TargetPlatform.android, TargetPlatform.iOS].contains(defaultTargetPlatform);

  Future<bool> ativo() async => (await SharedPreferences.getInstance()).getBool(_chave) ?? false;

  Future<void> configurar(bool ativar) async {
    if (!disponivel) throw StateError('Notificações push disponíveis no Android e iOS.');
    final prefs = await SharedPreferences.getInstance();
    final fcm = FirebaseMessaging.instance;
    if (ativar) {
      final permissoes = await fcm.requestPermission();
      if (permissoes.authorizationStatus != AuthorizationStatus.authorized && permissoes.authorizationStatus != AuthorizationStatus.provisional) {
        throw StateError('Autorize as notificações nas configurações do aparelho.');
      }
      await fcm.subscribeToTopic(_topico);
    } else {
      await fcm.unsubscribeFromTopic(_topico);
    }
    await prefs.setBool(_chave, ativar);
  }
}
