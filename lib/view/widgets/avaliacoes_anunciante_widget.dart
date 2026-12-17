import 'package:adota_facil/services/adota_api_service.dart';
import 'package:flutter/material.dart';

class AvaliacoesAnuncianteWidget extends StatefulWidget {
  final String anuncianteId;
  final AdotaApiService api;
  final bool inicialmenteAberto;
  const AvaliacoesAnuncianteWidget({super.key, required this.anuncianteId, this.api = const AdotaApiService(), this.inicialmenteAberto = false});
  @override
  State<AvaliacoesAnuncianteWidget> createState() => _AvaliacoesAnuncianteWidgetState();
}

class _AvaliacoesAnuncianteWidgetState extends State<AvaliacoesAnuncianteWidget> {
  final _itens = <Map<String, dynamic>>[];
  String? _cursor;
  bool _carregando = false, _aberto = false, _inicializado = false, _erro = false;
  final _cursores = <String>{};

  @override
  void initState() {
    super.initState();
    _aberto = widget.inicialmenteAberto;
    if (_aberto) _carregar(reiniciar: true);
  }

  Future<void> _carregar({bool reiniciar = false}) async {
    if (_carregando) return;
    setState(() { _carregando = true; _erro = false; });
    try {
      final dados = await widget.api.solicitar('/anunciantes/${Uri.encodeComponent(widget.anuncianteId)}/avaliacoes',
        autenticado: false, filtros: {if (!reiniciar && _cursor != null) 'cursor': _cursor!});
      final itens = (dados['itens'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final proximo = dados['proximo'] as String?;
      if (!mounted) return;
      setState(() {
        if (reiniciar) { _itens.clear(); _cursores.clear(); }
        final ids = _itens.map((e) => e['id']).toSet();
        _itens.addAll(itens.where((e) => ids.add(e['id'])));
        _cursor = proximo != null && _cursores.add(proximo) ? proximo : null;
        _inicializado = true;
      });
    } catch (_) {
      if (mounted) setState(() => _erro = true);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('Avaliações e comentários'),
    initiallyExpanded: _aberto,
    onExpansionChanged: (valor) {
      _aberto = valor;
      if (valor) _carregar(reiniciar: true);
    },
    children: [
      for (final item in _itens)
        ListTile(
          title: Text('★ ${item['nota']} / 5'),
          subtitle: Text((item['comentario'] as String?)?.trim().isNotEmpty == true
              ? item['comentario'] as String : 'Sem comentário'),
        ),
      if (_carregando) const LinearProgressIndicator(),
      if (_erro) ...[
        const Text('Não foi possível carregar as avaliações.'),
        TextButton(onPressed: () => _carregar(reiniciar: !_inicializado), child: const Text('Tentar novamente')),
      ],
      if (!_carregando && !_erro && _inicializado && _itens.isEmpty) const Text('Nenhuma avaliação registrada.'),
      if (!_carregando && !_erro && _cursor != null)
        TextButton(onPressed: () => _carregar(), child: const Text('Carregar mais avaliações')),
      if (!_carregando && _inicializado)
        TextButton(onPressed: () => _carregar(reiniciar: true), child: const Text('Atualizar avaliações')),
    ],
  );
}
