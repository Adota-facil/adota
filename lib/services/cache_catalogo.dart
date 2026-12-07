import 'dart:convert';

import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/services/adota_ambiente.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class CacheCatalogo {
  static final alteracaoCatalogo = ValueNotifier<int>(0);
  static void notificarAlteracao() => alteracaoCatalogo.value++;
  static const categorias = ['Todos', 'Cachorro', 'Gato', 'Outros'];
  static const validade = Duration(hours: 24);
  static const _maxCaracteres = 256000;
  final String escopo;
  final DateTime Function() _agora;

  CacheCatalogo({required this.escopo, DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  static CacheCatalogo? padrao() {
    if (!adotaApiPython || adotaEmuladores) return null;
    const endereco = String.fromEnvironment('ADOTA_API_URL');
    if (endereco.isEmpty) return null;
    return CacheCatalogo(escopo: endereco);
  }

  String chave(String categoria) =>
      'catalogo_publico_v1:${Uri.encodeComponent(escopo)}:$categoria';

  static bool urlPublicaCloudinary(String valor) {
    final uri = Uri.tryParse(valor);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host == 'res.cloudinary.com' &&
        uri.userInfo.isEmpty &&
        !uri.hasPort &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        uri.pathSegments.length >= 4 &&
        uri.pathSegments[1] == 'image' &&
        uri.pathSegments[2] == 'upload';
  }

  Future<List<PetModel>?> ler(String categoria) async {
    if (!categorias.contains(categoria)) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(chave(categoria));
      if (texto == null || texto.length > _maxCaracteres) return null;
      final dados = jsonDecode(texto) as Map<String, dynamic>;
      final salvoEm = DateTime.fromMillisecondsSinceEpoch(dados['salvoEm'] as int);
      final idade = _agora().difference(salvoEm);
      if (idade.isNegative || idade >= validade) {
        await prefs.remove(chave(categoria));
        return null;
      }
      final itens = dados['itens'] as List<dynamic>;
      if (itens.length > 25) return null;
      return itens.map((item) => PetModel.fromJson(item as Map<String, dynamic>)).where((p) => !p.adotado).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> salvar(String categoria, List<PetModel> animais) async {
    if (!categorias.contains(categoria)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final itens = animais.where((p) => !p.adotado).take(25).map((pet) => pet.copyWith(
        usuarioNome: '',
        fotoUrl: pet.fotoBase64.isEmpty && pet.fotosBase64.isEmpty &&
            urlPublicaCloudinary(pet.fotoUrl) ? pet.fotoUrl : '',
        fotos: pet.fotoBase64.isEmpty && pet.fotosBase64.isEmpty
            ? pet.fotos.where(urlPublicaCloudinary).toList() : const [],
        fotoBase64: '',
        fotosBase64: const [],
      ).toJson()).toList();
      final texto = jsonEncode({'salvoEm': _agora().millisecondsSinceEpoch, 'itens': itens});
      if (texto.length <= _maxCaracteres) {
        await prefs.setString(chave(categoria), texto);
      } else {
        await prefs.remove(chave(categoria));
      }
    } catch (_) {}
  }

  Future<void> limpar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final categoria in categorias) {
        await prefs.remove(chave(categoria));
      }
    } catch (_) {}
  }
}
