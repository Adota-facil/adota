import 'package:flutter/services.dart';

class CelularBrasileiro {
  CelularBrasileiro._();

  static String digitos(String texto) => texto.replaceAll(RegExp(r'[^0-9]'), '');

  static String normalizar(String texto) {
    final numeros = digitos(texto);
    if (numeros.length == 13 && numeros.startsWith('55')) {
      return numeros.substring(2);
    }
    return numeros;
  }

  static bool valido(String texto) =>
      RegExp(r'^[1-9][0-9]9[0-9]{8}$').hasMatch(normalizar(texto));

  static String? validar(String? texto, {bool obrigatorio = true}) {
    if (texto == null || texto.trim().isEmpty) {
      return obrigatorio ? 'Informe seu celular com DDD.' : null;
    }
    return valido(texto) ? null : 'Informe um celular válido com DDD e 9 dígitos.';
  }

  static String formatar(String texto) {
    final numeros = normalizar(texto);
    if (numeros.isEmpty) return '';
    if (numeros.length <= 2) return '($numeros';
    if (numeros.length <= 7) return '(${numeros.substring(0, 2)}) ${numeros.substring(2)}';
    return '(${numeros.substring(0, 2)}) ${numeros.substring(2, 7)}-${numeros.substring(7)}';
  }
}

class MascaraCelularBrasileiro extends TextInputFormatter {
  const MascaraCelularBrasileiro();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (!newValue.composing.isCollapsed) return newValue;
    if (!RegExp(r'^[0-9()+\s-]*$').hasMatch(newValue.text)) return oldValue;
    var numeros = CelularBrasileiro.normalizar(newValue.text);
    if (numeros.length > 11) return oldValue;

    var posicao = newValue.selection.isValid
        ? newValue.selection.extentOffset.clamp(0, newValue.text.length).toInt()
        : newValue.text.length;
    var antes = CelularBrasileiro.digitos(newValue.text.substring(0, posicao)).length;
    if (CelularBrasileiro.digitos(newValue.text).length == 13) {
      antes = (antes - 2).clamp(0, numeros.length).toInt();
    }
    if (newValue.text.length < oldValue.text.length &&
        numeros == CelularBrasileiro.normalizar(oldValue.text) &&
        oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        newValue.selection.extentOffset < oldValue.selection.extentOffset &&
        antes > 0) {
      numeros = numeros.substring(0, antes - 1) + numeros.substring(antes);
      antes--;
    }

    final formatado = CelularBrasileiro.formatar(numeros);
    posicao = 0;
    var contagem = 0;
    while (posicao < formatado.length && contagem < antes) {
      if (RegExp(r'[0-9]').hasMatch(formatado[posicao])) contagem++;
      posicao++;
    }
    if (antes == numeros.length) posicao = formatado.length;
    return TextEditingValue(
      text: formatado,
      selection: TextSelection.collapsed(offset: posicao),
    );
  }
}
