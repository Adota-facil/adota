import 'package:adota_facil/services/adota_api_service.dart';
import 'package:adota_facil/services/push_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatPushService {
  static final instance = ChatPushService._();
  ChatPushService._();

  bool get disponivel => PushService().disponivel;
  String _chave(String uid) => 'push_chat_$uid';
  String _tokenChave(String uid) => 'push_chat_token_$uid';
  Future<void> _fila = Future.value();

  Future<void> _executar(Future<void> Function() tarefa) {
    final proxima = _fila.then((_) => tarefa());
    _fila = proxima.then<void>((_) {}, onError: (Object _) {});
    return proxima;
  }

  Future<bool> ativo(String uid) async =>
      (await SharedPreferences.getInstance()).getBool(_chave(uid)) ?? false;

  Future<void> configurar(String uid, bool valor) => _executar(() async {
    if (!disponivel || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Entre na sua conta em um aparelho compatível.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (valor) {
      final permissao = await FirebaseMessaging.instance.requestPermission();
      if (!_permitido(permissao)) {
        throw StateError('Autorize as notificações nas configurações do aparelho.');
      }
      await _registrar(uid, prefs);
      await prefs.setBool(_chave(uid), true);
    } else {
      await _remover(uid, prefs);
      await prefs.setBool(_chave(uid), false);
    }
  });

  bool _permitido(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  Future<void> sincronizar() => _executar(() async {
    if (!disponivel) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || !await ativo(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    if (!_permitido(await FirebaseMessaging.instance.getNotificationSettings())) {
      await _remover(uid, prefs);
      return;
    }
    await _registrar(uid, prefs);
  });

  Future<void> _registrar(String uid, SharedPreferences prefs) async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Não foi possível registrar as notificações.');
    }
    final anterior = prefs.getString(_tokenChave(uid));
    if (anterior != null && anterior != token) await _remover(uid, prefs);
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    await const AdotaApiService().solicitar('/dispositivos/push', metodo: 'PUT', corpo: {'token': token});
    await prefs.setString(_tokenChave(uid), token);
  }

  Future<void> _remover(String uid, SharedPreferences prefs) async {
    final token = prefs.getString(_tokenChave(uid));
    if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) return;
    await const AdotaApiService().solicitar('/dispositivos/push/remover', corpo: {'token': token});
    await prefs.remove(_tokenChave(uid));
  }

  Future<void> antesDeSair() => _executar(() async {
    if (!disponivel) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    try {
      await _remover(uid, prefs).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Invalidar a instalação se não for possível desvincular no servidor.
      try {
        await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 5));
        await prefs.remove(_tokenChave(uid));
        if (await PushService().ativo()) {
          await FirebaseMessaging.instance.subscribeToTopic('novos_animais');
        }
      } catch (_) {}
    }
  });
}
