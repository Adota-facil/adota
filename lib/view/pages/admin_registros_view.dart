import 'package:adota_facil/services/adota_api_service.dart';
import 'package:flutter/material.dart';

class AdminRegistrosView extends StatefulWidget {
  final String colecao;
  final String titulo;
  const AdminRegistrosView({super.key, required this.colecao, required this.titulo});
  @override
  State<AdminRegistrosView> createState() => _AdminRegistrosViewState();
}
class _AdminRegistrosViewState extends State<AdminRegistrosView> {
  final _api = AdotaApiService();
  final List<Map<String,dynamic>> _itens = [];
  String? _cursor, _erro;
  bool _carregando = false, _temMais = true;

  @override
  void initState() { super.initState(); _carregar(); }

  Future<void> _carregar({bool reiniciar = false}) async {
    if (_carregando || (!_temMais && !reiniciar)) return;
    setState(() { _carregando = true; _erro = null; });
    try {
      final dados = await _api.solicitar('/admin/${widget.colecao}', filtros: {
        if (!reiniciar && _cursor != null) 'cursor': _cursor!,
      });
      if (!mounted) return;
      setState(() {
        if (reiniciar) _itens.clear();
        _itens.addAll((dados['itens'] as List).map((e) => Map<String,dynamic>.from(e as Map)));
        _cursor = dados['proximo'] as String?;
        _temMais = _cursor != null;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e is StateError ? e.message.toString() : 'Não foi possível consultar os registros.');
    } finally { if (mounted) setState(() => _carregando = false); }
  }

  Future<void> _acao(Map<String,dynamic> item, String acao) async {
    final motivo = await showDialog<String>(context: context, builder: (_) => _MotivoDialog(acao: acao));
    if (!mounted || motivo == null) return;
    setState(() => _carregando = true);
    try {
      await _api.solicitar('/admin/${widget.colecao}/${Uri.encodeComponent(item['id'].toString())}/$acao', corpo: {'motivo': motivo});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ação registrada na auditoria.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is StateError ? e.message.toString() : 'Não foi possível realizar a ação.')));
    } finally { if (mounted) setState(() => _carregando = false); }
    if (mounted) await _carregar(reiniciar: true);
  }

  Widget _registro(Map<String,dynamic> item) {
    final titulo = item['nome'] ?? item['acao'] ?? (item['tipo'] == 'usuario' ? 'Denúncia de usuário (${item['perfilDenunciado']})' : 'Denúncia ${item['animalId']}');
    final campos = item.entries.where((e) => !['nome','id'].contains(e.key)).map((e) => '${e.key}: ${e.value ?? "-"}').join('\n');
    final acao = widget.colecao == 'animais' ? 'arquivar' : widget.colecao == 'denuncias' && item['status'] == 'pendente' ? 'resolver' : widget.colecao == 'usuarios' && item['administrador'] != true && item['contaInexistente'] != true ? (item['bloqueado'] == true ? 'desbloquear' : 'bloquear') : null;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(titulo.toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
      SelectableText('ID: ${item['id']}\n$campos'),
      if (acao != null) OutlinedButton(onPressed: _carregando ? null : () => _acao(item, acao), child: Text({'arquivar':'Arquivar anúncio','resolver':'Resolver denúncia','bloquear':'Bloquear usuário','desbloquear':'Desbloquear usuário'}[acao] ?? acao)),
    ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.titulo)),
    body: RefreshIndicator(
      onRefresh: () => _carregar(reiniciar: true),
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
        if (_erro != null) Text(_erro!, style: const TextStyle(color: Colors.red)),
        for (final item in _itens) _registro(item),
        if (_carregando) const Center(child: CircularProgressIndicator()),
        if (!_carregando && _itens.isEmpty && _erro == null) const Text('Nenhum registro encontrado.'),
        if (_temMais && !_carregando) OutlinedButton(onPressed: _carregar, child: const Text('Carregar mais')),
      ]),
    ),
  );
}

class _MotivoDialog extends StatefulWidget {
  final String acao;
  const _MotivoDialog({required this.acao});
  @override
  State<_MotivoDialog> createState() => _MotivoDialogState();
}
class _MotivoDialogState extends State<_MotivoDialog> {
  final _motivo = TextEditingController();
  @override
  void dispose() { _motivo.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text({'arquivar':'Confirmar arquivamento','resolver':'Resolver denúncia','bloquear':'Bloquear usuário','desbloquear':'Desbloquear usuário'}[widget.acao] ?? 'Confirmar ação'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      if (widget.acao == 'arquivar') const Text('O anúncio deixará de aparecer ao público e será preservado no arquivo administrativo.'),
      TextField(controller: _motivo, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'Motivo da ação'), onChanged: (_) => setState(() {})),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _motivo.text.trim().length < 5 ? null : () => Navigator.pop(context, _motivo.text.trim()), child: const Text('Confirmar')),
    ],
  );
}
