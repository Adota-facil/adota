import 'dart:async';
import 'dart:math';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:flutter/material.dart';

class ConversasView extends StatefulWidget {
  final AdotaApiService api;
  const ConversasView({super.key, this.api = const AdotaApiService()});

  @override
  State<ConversasView> createState() => _ConversasViewState();
}

class _ConversasViewState extends State<ConversasView> {
  final _itens = <Map<String, dynamic>>[];
  String? _cursor, _erro;
  bool _carregando = false, _mais = true;

  @override
  void initState() {
    super.initState();
    _carregar(reiniciar: true);
  }

  Future<void> _carregar({bool reiniciar = false}) async {
    if (_carregando || (!_mais && !reiniciar)) return;
    setState(() { _carregando = true; _erro = null; });
    try {
      final dados = await widget.api.solicitar('/conversas', filtros: {
        if (!reiniciar && _cursor != null) 'cursor': _cursor!,
      });
      final novos = (dados['itens'] as List).map((e) => Map<String, dynamic>.from(e as Map));
      if (!mounted) return;
      setState(() {
        if (reiniciar) _itens.clear();
        final ids = _itens.map((e) => e['id']).toSet();
        _itens.addAll(novos.where((e) => ids.add(e['id'])));
        _itens.sort((a, b) => (b['atualizadoEm'] ?? '').toString().compareTo((a['atualizadoEm'] ?? '').toString()));
        _cursor = dados['proximo'] as String?;
        _mais = _cursor != null;
      });
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível carregar suas conversas.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Minhas conversas'), actions: [
      IconButton(tooltip: 'Atualizar conversas', onPressed: _carregando ? null : () => _carregar(reiniciar: true), icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(top: false, child: RefreshIndicator(
      onRefresh: () => _carregar(reiniciar: true),
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        for (final c in _itens)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.chat_bubble_outline)),
            title: Text(c['nome'].toString()),
            subtitle: Text('Sobre: ${c['petNome']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatAdocaoView(
                conversaId: c['id'].toString(), nome: c['nome'].toString(), petNome: c['petNome'].toString(), api: widget.api,
              )));
              if (mounted) await _carregar(reiniciar: true);
            },
          ),
        if (_carregando) const Center(child: CircularProgressIndicator()),
        if (_erro != null) Padding(padding: const EdgeInsets.all(16), child: Text(_erro!)),
        if (!_carregando && _erro != null)
          TextButton(onPressed: () => _carregar(reiniciar: _itens.isEmpty), child: const Text('Tentar novamente')),
        if (!_carregando && _erro == null && _mais)
          TextButton(onPressed: () => _carregar(), child: const Text('Mais conversas')),
        if (!_carregando && _erro == null && !_mais && _itens.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Text('Você ainda não possui conversas. Abra um anúncio e toque em Entrar em contato.')),
      ]),
    )),
  );
}

class ChatAdocaoView extends StatefulWidget {
  final String conversaId, nome, petNome;
  final AdotaApiService api;
  const ChatAdocaoView({super.key, required this.conversaId, required this.nome,
    required this.petNome, this.api = const AdotaApiService()});

  @override
  State<ChatAdocaoView> createState() => _ChatAdocaoViewState();
}

class _ChatAdocaoViewState extends State<ChatAdocaoView> with WidgetsBindingObserver {
  final _texto = TextEditingController();
  final _mensagens = <Map<String, dynamic>>[];
  Timer? _timer;
  String? _cursor, _erro, _envioId, _envioTexto;
  bool _carregando = false, _enviando = false, _inicializado = false;
  bool _ativo = true;

  bool _denunciando = false;

  Future<void> _denunciar() async {
    if (_denunciando) return;
    final motivo = await showDialog<String>(context: context, builder: (_) => const _MotivoDenunciaDialog());
    if (!mounted || motivo == null || _denunciando) return;
    setState(() => _denunciando = true);
    try {
      await widget.api.solicitar('/conversas/${Uri.encodeComponent(widget.conversaId)}/denunciar', corpo: {'motivo': motivo});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Denúncia encaminhada para análise.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is StateError ? e.message.toString() : 'Não foi possível enviar a denúncia.')));
    } finally {
      if (mounted) setState(() => _denunciando = false);
    }
  }

  String get _rota => '/conversas/${Uri.encodeComponent(widget.conversaId)}/mensagens';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _carregar();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && _ativo && ModalRoute.of(context)?.isCurrent == true && !_enviando) {
        _carregar(silencioso: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _ativo = state == AppLifecycleState.resumed;
    if (_ativo && mounted) _carregar(silencioso: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _texto.dispose();
    super.dispose();
  }

  Future<void> _carregar({bool antigas = false, bool silencioso = false}) async {
    if (_carregando || (antigas && _cursor == null)) return;
    setState(() { _carregando = true; if (!silencioso) _erro = null; });
    final incremental = !antigas && _inicializado && _mensagens.isNotEmpty;
    try {
      final dados = await widget.api.solicitar(_rota, filtros: {
        if (antigas) 'cursor': _cursor!,
        if (incremental) 'depois': _mensagens.first['id'].toString(),
      });
      final novas = (dados['itens'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (!mounted) return;
      setState(() {
        final ids = _mensagens.map((e) => e['id']).toSet();
        _mensagens.addAll(novas.where((e) => ids.add(e['id'])));
        _mensagens.sort((a, b) {
          final data = (b['criadoEm'] ?? '').toString().compareTo((a['criadoEm'] ?? '').toString());
          return data != 0 ? data : b['id'].toString().compareTo(a['id'].toString());
        });
        if (antigas || !incremental) _cursor = dados['proximo'] as String?;
        _inicializado = true;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        if (e is StateError && ['Sessão inválida.', 'Conta indisponível.', 'Conversa indisponível.', 'Entre na sua conta.'].contains(e.message)) {
          _mensagens.clear(); _cursor = null; _inicializado = false;
        }
        _erro = 'Não foi possível atualizar a conversa.';
      });
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _enviar() async {
    final texto = _texto.text.trim();
    if (texto.isEmpty || _enviando || !_inicializado) return;
    if (_envioId == null || _envioTexto != texto) {
      final random = Random.secure();
      _envioId = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      _envioTexto = texto;
    }
    setState(() => _enviando = true);
    try {
      await widget.api.solicitar(_rota, corpo: {'id': _envioId, 'texto': texto});
      if (!mounted) return;
      if (_texto.text.trim() == texto) _texto.clear();
      _envioId = null; _envioTexto = null;
      await _carregar();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível enviar. Tente novamente.')));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
      Text('Sobre: ${widget.petNome}', style: const TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
    ]), actions: [
      IconButton(tooltip: 'Denunciar participante', onPressed: !_inicializado || _denunciando ? null : _denunciar, icon: const Icon(Icons.flag_outlined)),
      IconButton(tooltip: 'Atualizar mensagens', onPressed: _carregando ? null : () => _carregar(), icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(top: false, child: Column(children: [
      const Padding(padding: EdgeInsets.all(10), child: Text('Conversa privada. Mensagens criptografadas no banco.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 12))),
      if (_carregando) const LinearProgressIndicator(minHeight: 2),
      if (_erro != null) Padding(padding: const EdgeInsets.all(8), child: Text(_erro!)),
      Expanded(child: _mensagens.isEmpty ? Center(child: Text(_inicializado
        ? 'Inicie a conversa sobre a adoção.' : 'Carregando conversa…')) : ListView.builder(
        reverse: true, padding: const EdgeInsets.all(12),
        itemCount: _mensagens.length + (_cursor != null ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == _mensagens.length) return TextButton(
            onPressed: _carregando ? null : () => _carregar(antigas: true), child: const Text('Mensagens anteriores'));
          final m = _mensagens[i], minha = m['minha'] == true;
          final data = DateTime.tryParse(m['criadoEm']?.toString() ?? '')?.toLocal();
          final hora = data == null ? '' : '${data.hour.toString().padLeft(2, '0')}:${data.minute.toString().padLeft(2, '0')}';
          return Align(alignment: minha ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: .82, alignment: minha ? Alignment.centerRight : Alignment.centerLeft,
              child: Card(color: minha ? const Color(0xFFE4F2FF) : const Color(0xFFF0F0F0),
                child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(m['texto'].toString(), style: const TextStyle(color: Colors.black87)),
                    if (hora.isNotEmpty) Align(alignment: Alignment.centerRight, child: Text(hora, style: const TextStyle(fontSize: 11, color: Colors.black54)))])))));
        },
      )),
      Padding(padding: const EdgeInsets.all(10), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: TextField(controller: _texto, enabled: _inicializado && !_enviando,
          minLines: 1, maxLines: 4, maxLength: 2000,
          decoration: const InputDecoration(hintText: 'Escreva sua mensagem', border: OutlineInputBorder(), counterText: ''))),
        const SizedBox(width: 8),
        IconButton.filled(onPressed: !_inicializado || _enviando ? null : _enviar,
          tooltip: 'Enviar mensagem', icon: const Icon(Icons.send)),
      ])),
    ])),
  );
}

class _MotivoDenunciaDialog extends StatefulWidget {
  const _MotivoDenunciaDialog();
  @override
  State<_MotivoDenunciaDialog> createState() => _MotivoDenunciaDialogState();
}

class _MotivoDenunciaDialogState extends State<_MotivoDenunciaDialog> {
  final _motivo = TextEditingController();
  @override
  void dispose() { _motivo.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Denunciar participante'),
    scrollable: true,
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Informe o ocorrido. As mensagens privadas não serão anexadas automaticamente.'),
      TextField(controller: _motivo, maxLines: 3, maxLength: 500,
        decoration: const InputDecoration(labelText: 'Motivo da denúncia'), onChanged: (_) => setState(() {})),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _motivo.text.trim().length < 5 ? null : () => Navigator.pop(context, _motivo.text.trim()), child: const Text('Enviar denúncia')),
    ],
  );
}
