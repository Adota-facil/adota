import 'dart:convert';
import 'dart:typed_data';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:share_plus/share_plus.dart';

class RelatorioDashboardService {
  static const rotulos = {
    'totalAnimais':'Animais cadastrados (histórico)', 'adotados':'Adotados', 'disponiveis':'Disponíveis',
    'arquivados':'Arquivados sem adoção', 'taxaAdocao':'Taxa de adoção (%)', 'caes':'Cães',
    'gatos':'Gatos', 'outros':'Outros', 'vacinados':'Vacinados', 'castrados':'Castrados',
    'machos':'Machos', 'femeas':'Fêmeas', 'aguardando90Dias':'Aguardando há 90 dias',
    'tempoMedioDias':'Tempo médio até adoção (dias)', 'adocoesSemData':'Adoções sem data',
    'usuarios':'Usuários (global)', 'anunciantes':'Anunciantes (global)', 'ongs':'ONGs (global)',
    'solicitacoes':'Solicitações (global)', 'solicitacoesPendentes':'Solicitações pendentes (global)',
  };

  List<List<String>> _linhas(Map<String,dynamic> dados, Map<String,String> filtros) => [
    ['Adota Fácil - Relatório administrativo',''],
    ['Gerado em',DateTime.now().toIso8601String()],
    for (final filtro in filtros.entries) [filtro.key,filtro.value],
    ['Indicador','Valor'],
    for (final r in rotulos.entries) [r.value,dados[r.key]?.toString() ?? 'Não informado'],
    ['Mês','Cadastros','Adoções'],
    for (final item in dados['mensal'] as List? ?? []) [item['mes'].toString(),item['cadastrados'].toString(),item['adotados'].toString()],
    ['Localidade','Total'],
    for (final item in (dados['localidades'] as Map? ?? {}).entries) [item.key.toString(),item.value.toString()],
  ];

  String _csvCampo(String v) {
    final seguro = RegExp(r'^\s*[=+@\-]').hasMatch(v) ? "'$v" : v;
    return '"${seguro.replaceAll('"','""')}"';
  }

  Uint8List gerarCsv(Map<String,dynamic> dados, Map<String,String> filtros) {
    final texto = _linhas(dados,filtros).map((l)=>l.map(_csvCampo).join(';')).join('\r\n');
    return Uint8List.fromList([0xef,0xbb,0xbf,...utf8.encode(texto)]);
  }

  Future<void> compartilharCsv(Map<String,dynamic> dados, Map<String,String> filtros) async {
    final bytes = gerarCsv(dados, filtros);
    await SharePlus.instance.share(ShareParams(files:[XFile.fromData(bytes,mimeType:'text/csv')],fileNameOverrides:['adota-facil-relatorio.csv']));
  }

  Future<Uint8List> gerarPdf(Map<String,dynamic> dados, Map<String,String> filtros) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, build: (context) => [
      pw.Header(level:0, text:'Adota Fácil | Relatório administrativo'),
      pw.Text('Gerado em ${DateTime.now().toIso8601String()}'),
      for (final filtro in filtros.entries) pw.Text('${filtro.key}: ${filtro.value}'),
      pw.SizedBox(height:12),
      pw.TableHelper.fromTextArray(headers:['Indicador','Valor'],data:rotulos.entries.map((r)=>[r.value,dados[r.key]?.toString() ?? 'Não informado']).toList()),
      pw.SizedBox(height:12),
      pw.Header(level:1,text:'Evolução mensal'),
      pw.TableHelper.fromTextArray(headers:['Mês','Cadastros','Adoções'],data:(dados['mensal'] as List? ?? []).map((m)=>[m['mes'].toString(),m['cadastrados'].toString(),m['adotados'].toString()]).toList()),
      pw.Header(level:1,text:'Localidades'),
      pw.TableHelper.fromTextArray(headers:['Localidade','Total'],data:(dados['localidades'] as Map? ?? {}).entries.map((e)=>[e.key.toString(),e.value.toString()]).toList()),
    ]));
    return doc.save();
  }

  Future<void> compartilharPdf(Map<String,dynamic> dados, Map<String,String> filtros) async {
    await SharePlus.instance.share(ShareParams(files:[XFile.fromData(await gerarPdf(dados, filtros),mimeType:'application/pdf')],fileNameOverrides:['adota-facil-relatorio.pdf']));
  }
}
