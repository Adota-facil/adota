import 'package:adota_facil/services/celular_brasileiro.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue valor(String texto, [int? cursor]) => TextEditingValue(
  text: texto, selection: TextSelection.collapsed(offset: cursor ?? texto.length),
);

void main() {
  const mascara = MascaraCelularBrasileiro();

  test('formata progressivamente o celular brasileiro', () {
    var anterior = valor('');
    for (final digito in '87912345678'.split('')) {
      anterior = mascara.formatEditUpdate(anterior, valor(anterior.text + digito));
    }
    expect(anterior.text, '(87) 91234-5678');
    expect(anterior.selection.extentOffset, 15);
    expect(CelularBrasileiro.normalizar(anterior.text), '87912345678');
  });

  test('aceita número colado com código brasileiro e sem pontuação', () {
    expect(mascara.formatEditUpdate(valor(''), valor('+55 (87) 91234-5678')).text, '(87) 91234-5678');
    expect(mascara.formatEditUpdate(valor(''), valor('87912345678')).text, '(87) 91234-5678');
  });

  test('recusa excesso de dígitos e letras', () {
    final completo = valor('(87) 91234-5678');
    expect(mascara.formatEditUpdate(completo, valor('${completo.text}9')), completo);
    expect(mascara.formatEditUpdate(completo, valor('${completo.text}a')), completo);
  });

  test('permite apagar e editar sem travar nos separadores', () {
    expect(mascara.formatEditUpdate(valor('(87) 91234-5678'), valor('(87) 91234-567')).text, '(87) 91234-567');
    final apagado = mascara.formatEditUpdate(valor('(87) 91234-5678', 11), valor('(87) 912345678', 10));
    expect(apagado.text, '(87) 91235-678');
    expect(apagado.selection.extentOffset, 9);
  });

  test('valida DDD, quantidade de dígitos e início do número móvel', () {
    expect(CelularBrasileiro.validar('(87) 91234-5678'), isNull);
    expect(CelularBrasileiro.validar(''), isNotNull);
    expect(CelularBrasileiro.validar('8791234567'), isNotNull);
    expect(CelularBrasileiro.validar('07812345678'), isNotNull);
    expect(CelularBrasileiro.validar('87312345678'), isNotNull);
    expect(CelularBrasileiro.validar('', obrigatorio: false), isNull);
  });
}
