import 'package:cloud_firestore/cloud_firestore.dart';

class PetModel {
  static const String _generoPadrao = 'macho';

  final String id;
  final String nome;
  final String especie;
  final String statusSaude;
  final String idade;
  final String porte;
  final String genero;
  final String fotoUrl;
  final bool adotado;
  final DateTime? criadoEm;
  final String raca;
  final String descricao;
  final String localizacao;
  final String anuncianteId;
  final String usuarioNome;
  final List<String> fotos;
  final String fotoBase64;
  final List<String> fotosBase64;

  const PetModel({
    required this.id,
    required this.nome,
    required this.especie,
    required this.statusSaude,
    required this.idade,
    required this.porte,
    required this.genero,
    this.fotoUrl = '',
    this.adotado = false,
    this.criadoEm,
    this.raca = '',
    this.descricao = '',
    this.localizacao = '',
    this.anuncianteId = '',
    this.usuarioNome = '',
    this.fotos = const [],
    this.fotoBase64 = '',
    this.fotosBase64 = const [],
  });

  String get informacoesFormatadas =>
      '$especie • $statusSaude\n$idade • $porte';

  static String montarStatusSaude({
    required bool castrado,
    required bool vacinado,
  }) {
    return [if (castrado) 'Castrado', if (vacinado) 'Vacinado'].join(', ');
  }

  List<String> get tagsSaude => statusSaude
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  factory PetModel._fromMap(
    Map<String, dynamic> data, {
    required String id,
    required DateTime? criadoEm,
  }) {
    String texto(String campo, [String padrao = '']) {
      final valor = data[campo];
      return valor is String ? valor : padrao;
    }

    List<String> listaDeFotos(String campo) {
      final valor = data[campo];
      return valor is List ? valor.whereType<String>().toList() : const [];
    }

    final fotosBase64 = listaDeFotos('fotosBase64');
    return PetModel(
      id: id,
      nome: texto('nome'),
      especie: texto('especie'),
      statusSaude: texto('statusSaude'),
      idade: texto('idade'),
      porte: texto('porte'),
      genero: texto('genero', _generoPadrao),
      fotoUrl: texto('fotoUrl'),
      adotado: data['adotado'] == true,
      criadoEm: criadoEm,
      raca: texto('raca'),
      descricao: texto('descricao'),
      localizacao: texto('localizacao'),
      anuncianteId: texto('anuncianteId'),
      usuarioNome: texto('usuarioNome'),
      fotos: listaDeFotos('fotos'),
      fotoBase64: texto(
        'fotoBase64',
        fotosBase64.isEmpty ? '' : fotosBase64.first,
      ),
      fotosBase64: fotosBase64,
    );
  }

  factory PetModel.fromJson(Map<String, dynamic> json) {
    return PetModel._fromMap(
      json,
      id: json['id'] ?? '',
      criadoEm: json['criadoEm'] != null
          ? DateTime.tryParse(json['criadoEm'].toString())
          : null,
    );
  }

  factory PetModel.fromFirestore(Map<String, dynamic> data, String documentId) {
    return PetModel._fromMap(
      data,
      id: documentId,
      criadoEm: _converterData(data['criadoEm']),
    );
  }

  static DateTime? _converterData(dynamic valor) {
    if (valor is Timestamp) return valor.toDate();
    if (valor is DateTime) return valor;
    if (valor is String) return DateTime.tryParse(valor);
    return null;
  }

  Map<String, dynamic> get _camposComuns => {
    'nome': nome,
    'especie': especie,
    'statusSaude': statusSaude,
    'idade': idade,
    'porte': porte,
    'genero': genero,
    'fotoUrl': fotoUrl,
    'adotado': adotado,
    'raca': raca,
    'descricao': descricao,
    'localizacao': localizacao,
    'anuncianteId': anuncianteId,
    'usuarioNome': usuarioNome,
    'fotos': fotos,
    if (fotosBase64.isEmpty || fotoBase64.isEmpty) 'fotoBase64': fotoBase64,
    'fotosBase64': fotosBase64,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    ..._camposComuns,
    'criadoEm': criadoEm?.toIso8601String(),
  };

  Map<String, dynamic> toFirestore() => {
    ..._camposComuns,
    'criadoEm': criadoEm != null
        ? Timestamp.fromDate(criadoEm!)
        : FieldValue.serverTimestamp(),
  };

  PetModel copyWith({
    String? id,
    String? nome,
    String? especie,
    String? statusSaude,
    String? idade,
    String? porte,
    String? genero,
    String? fotoUrl,
    bool? adotado,
    DateTime? criadoEm,
    String? raca,
    String? descricao,
    String? localizacao,
    String? anuncianteId,
    String? usuarioNome,
    List<String>? fotos,
    String? fotoBase64,
    List<String>? fotosBase64,
  }) {
    return PetModel(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      especie: especie ?? this.especie,
      statusSaude: statusSaude ?? this.statusSaude,
      idade: idade ?? this.idade,
      porte: porte ?? this.porte,
      genero: genero ?? this.genero,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      adotado: adotado ?? this.adotado,
      criadoEm: criadoEm ?? this.criadoEm,
      raca: raca ?? this.raca,
      descricao: descricao ?? this.descricao,
      localizacao: localizacao ?? this.localizacao,
      anuncianteId: anuncianteId ?? this.anuncianteId,
      usuarioNome: usuarioNome ?? this.usuarioNome,
      fotos: fotos ?? this.fotos,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      fotosBase64: fotosBase64 ?? this.fotosBase64,
    );
  }
}
