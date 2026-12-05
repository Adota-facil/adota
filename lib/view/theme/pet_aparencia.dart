import 'package:adota_facil/models/pet_model.dart';
import 'package:flutter/material.dart';

extension PetAparencia on PetModel {
  bool get _ehFemea => ['fêmea','femea'].contains(genero.toLowerCase());
  IconData get iconeGenero => _ehFemea ? Icons.female : Icons.male;
  Color get corGenero => _ehFemea ? Colors.pink : Colors.blue;
}
