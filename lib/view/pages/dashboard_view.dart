import 'dart:math' as math;

import 'package:adota_facil/controllers/dashboard_controller.dart';
import 'package:adota_facil/models/repositories/dashboard_repository.dart';
import 'package:adota_facil/services/relatorio_dashboard_service.dart';
import 'package:flutter/material.dart';

const _azul = Color(0xFF2477B8);
const _verde = Color(0xFF27815B);
const _laranja = Color(0xFFB5651D);

class DashboardView extends StatefulWidget {
  final DashboardRepository? repositorio;
  const DashboardView({super.key, this.repositorio});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  late final DashboardController _controller;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    _controller = DashboardController(widget.repositorio ?? DashboardRepository());
    _controller.carregar();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _filtros() async {
    final filtros = _controller.filtrosAplicados;
    final novos = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FiltrosDashboard(iniciais: filtros),
    );
    if (!mounted || novos == null) return;
    await _controller.carregar(filtros: novos);
  }

  Future<void> _exportar(String formato) async {
    final dados = _controller.dados;
    if (dados == null || _controller.carregando) return;
    try {
      final servico = RelatorioDashboardService();
      if (formato == 'pdf') {
        await servico.compartilharPdf(dados, _controller.filtrosAplicados);
      } else {
        await servico.compartilharCsv(dados, _controller.filtrosAplicados);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível exportar o relatório.')),
        );
      }
    }
  }

  String _resumoFiltros(Map<String, String> filtros) {
    if (filtros.isEmpty) return 'Todas as espécies · Todo o período';
    return [
      if (filtros['especie'] case final especie?) especie,
      if (filtros['localizacao'] case final local?) local,
      if (filtros.containsKey('inicio') && filtros.containsKey('fim'))
        '${filtros['inicio']} a ${filtros['fim']}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final dados = _controller.dados;
      final carregando = _controller.carregando;
      return Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          title: const Text('Dashboard'),
          actions: [
            IconButton(
              tooltip: 'Atualizar indicadores',
              onPressed: carregando ? null : () => _controller.carregar(
                filtros: _controller.filtrosAplicados,
              ),
              icon: const Icon(Icons.refresh),
            ),
            PopupMenuButton<String>(
              tooltip: 'Exportar relatório',
              enabled: dados != null && !carregando,
              onSelected: _exportar,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'pdf', child: Text('Exportar PDF')),
                PopupMenuItem(value: 'csv', child: Text('Exportar CSV')),
              ],
              icon: const Icon(Icons.download_outlined),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(child: Text(_resumoFiltros(_controller.filtrosAplicados),
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                    )),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: carregando ? null : _filtros,
                      icon: const Icon(Icons.tune, size: 18),
                      label: const Text('Filtros'),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final (i, titulo, icone) in const [
                      (0, 'Visão geral', Icons.dashboard_outlined),
                      (1, 'Animais', Icons.pets),
                      (2, 'Histórico', Icons.bar_chart),
                      (3, 'Usuários', Icons.people_outline),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(icone, size: 16),
                          label: Text(titulo),
                          selected: _aba == i,
                          onSelected: (_) => setState(() => _aba = i),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (carregando) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: _controller.erro != null
                    ? Center(child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.cloud_off_outlined, size: 36),
                          const SizedBox(height: 12),
                          Text(_controller.erro!, textAlign: TextAlign.center),
                          TextButton(
                            onPressed: () => _controller.carregar(filtros: _controller.filtrosAplicados),
                            child: const Text('Tentar novamente'),
                          ),
                        ]),
                      ))
                    : dados == null
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: () => _controller.carregar(filtros: _controller.filtrosAplicados),
                            child: ListView(
                              key: ValueKey(_aba),
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                if (_aba == 0) ..._visaoGeral(dados),
                                if (_aba == 1) ..._animais(dados),
                                if (_aba == 2) ..._historico(dados),
                                if (_aba == 3) ..._usuarios(dados),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _visaoGeral(Map<String, dynamic> d) => [
    const _Titulo('Resumo dos animais', 'Considera os filtros de cadastro aplicados.'),
    _GradeIndicadores([
      ('Cadastrados', d['totalAnimais'], Icons.pets, _azul),
      ('Adotados', d['adotados'], Icons.favorite_outline, _verde),
      ('Disponíveis', d['disponiveis'], Icons.home_outlined, _azul),
      ('Arquivados sem adoção', d['arquivados'], Icons.inventory_2_outlined, _laranja),
    ]),
    const SizedBox(height: 12),
    _Painel(
      titulo: 'Taxa de adoção',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(d['taxaAdocao'] == null ? '—' : "${d['taxaAdocao']}%",
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: _verde)),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _numero(d['taxaAdocao']).clamp(0, 100).toDouble() / 100,
          color: _verde, minHeight: 9, borderRadius: BorderRadius.circular(8),
        ),
      ]),
    ),
    _Painel(
      titulo: 'Distribuição por espécie',
      child: Column(children: [
        for (final (rotulo, chave, cor) in const [
          ('Cães', 'caes', _azul), ('Gatos', 'gatos', _laranja), ('Outros', 'outros', _verde),
        ])
          _Barra(rotulo, d[chave], _numero(d['totalAnimais']), cor),
      ]),
    ),
  ];

  List<Widget> _animais(Map<String, dynamic> d) => [
    const _Titulo('Perfil dos animais', 'Indicadores do período de cadastro.'),
    _GradeIndicadores([
      ('Cães', d['caes'], Icons.pets, _azul),
      ('Gatos', d['gatos'], Icons.pets, _laranja),
      ('Outros', d['outros'], Icons.pets, _verde),
      ('Vacinados', d['vacinados'], Icons.vaccines_outlined, _verde),
      ('Castrados', d['castrados'], Icons.health_and_safety_outlined, _verde),
      ('Machos', d['machos'], Icons.male, _azul),
      ('Fêmeas', d['femeas'], Icons.female, _laranja),
    ]),
    const SizedBox(height: 12),
    const _Titulo('Atenção às adoções', 'Acompanhe o tempo de espera e a qualidade dos registros.'),
    _GradeIndicadores([
      ('Aguardando há 90 dias', d['aguardando90Dias'], Icons.schedule, _laranja),
      ('Tempo médio (dias)', d['tempoMedioDias'], Icons.timelapse, _azul),
      ('Adoções sem data', d['adocoesSemData'], Icons.event_busy, _laranja),
    ]),
    const SizedBox(height: 12),
    _Painel(
      titulo: 'Localidades',
      child: _Localidades(d['localidades']),
    ),
  ];

  List<Widget> _historico(Map<String, dynamic> d) => [
    const _Titulo('Evolução das adoções', 'Por mês e data de cada evento.'),
    _Painel(
      titulo: 'Cadastros e adoções',
      child: _SerieMensal(dados: d['mensal'], chaveA: 'cadastrados',
        chaveB: 'adotados', rotuloA: 'Cadastros', rotuloB: 'Adoções'),
    ),
    _Painel(
      titulo: 'Histórico de transições',
      subtitulo: 'Desde a ativação do registro. Filtros de espécie e período se aplicam; localização não.',
      child: _SerieMensal(dados: d['transicoes'], chaveA: 'adocoes',
        chaveB: 'reaberturas', rotuloA: 'Adoções', rotuloB: 'Reaberturas'),
    ),
  ];

  List<Widget> _usuarios(Map<String, dynamic> d) => [
    const _Titulo('Usuários e organizações', 'Indicadores globais, sem filtros.'),
    _GradeIndicadores([
      ('Usuários', d['usuarios'], Icons.people_outline, _azul),
      ('Anunciantes', d['anunciantes'], Icons.campaign_outlined, _azul),
      ('ONGs', d['ongs'], Icons.volunteer_activism_outlined, _verde),
    ]),
    const SizedBox(height: 16),
    const _Titulo('Solicitações', 'Totais globais.'),
    _GradeIndicadores([
      ('Solicitações', d['solicitacoes'], Icons.assignment_outlined, _azul),
      ('Pendentes', d['solicitacoesPendentes'], Icons.pending_actions, _laranja),
    ]),
  ];
}

num _numero(Object? valor) => valor is num ? valor : 0;

class _Titulo extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  const _Titulo(this.titulo, this.subtitulo);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(titulo, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 3),
      Text(subtitulo, style: Theme.of(context).textTheme.bodySmall),
    ]),
  );
}

class _GradeIndicadores extends StatelessWidget {
  final List<(String, Object?, IconData, Color)> itens;
  const _GradeIndicadores(this.itens);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final escala = MediaQuery.textScalerOf(context).scale(14) / 14;
      final colunas = c.maxWidth / escala >= 720 ? 4
          : c.maxWidth / escala >= 480 ? 3
          : c.maxWidth / escala >= 260 ? 2 : 1;
      final largura = (c.maxWidth - 10 * (colunas - 1)) / colunas;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        for (final (titulo, valor, icone, cor) in itens)
          SizedBox(
            width: largura,
            child: Container(
              constraints: const BoxConstraints(minHeight: 114),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE3E8EE)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icone, color: cor, size: 22),
                const SizedBox(height: 7),
                Text(valor?.toString() ?? '—', style: TextStyle(fontSize: 25,
                  fontWeight: FontWeight.w800, color: cor)),
                const SizedBox(height: 3),
                Text(titulo, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
      ]);
    },
  );
}

class _Painel extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final Widget child;
  const _Painel({required this.titulo, this.subtitulo, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE3E8EE)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      if (subtitulo != null) ...[
        const SizedBox(height: 4),
        Text(subtitulo!, style: Theme.of(context).textTheme.bodySmall),
      ],
      const SizedBox(height: 14),
      child,
    ]),
  );
}

class _Barra extends StatelessWidget {
  final String titulo;
  final Object? valor;
  final num total;
  final Color cor;
  const _Barra(this.titulo, this.valor, this.total, this.cor);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(children: [
      Row(children: [
        Expanded(child: Text(titulo)),
        Text(valor?.toString() ?? '—', style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 5),
      LinearProgressIndicator(
        value: total > 0 ? (_numero(valor) / total).clamp(0.0, 1.0).toDouble() : 0,
        minHeight: 7, color: cor, borderRadius: BorderRadius.circular(6),
        backgroundColor: const Color(0xFFEDF0F4),
      ),
    ]),
  );
}

class _SerieMensal extends StatefulWidget {
  final Object? dados;
  final String chaveA, chaveB, rotuloA, rotuloB;
  const _SerieMensal({required this.dados, required this.chaveA, required this.chaveB,
    required this.rotuloA, required this.rotuloB});

  @override
  State<_SerieMensal> createState() => _SerieMensalState();
}

class _SerieMensalState extends State<_SerieMensal> {
  int _pagina = 0;

  @override
  void didUpdateWidget(covariant _SerieMensal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.dados, widget.dados)) _pagina = 0;
  }

  @override
  Widget build(BuildContext context) {
    final itens = (widget.dados is List ? widget.dados as List : const [])
        .whereType<Map>().toList()
      ..sort((a, b) => b['mes'].toString().compareTo(a['mes'].toString()));
    if (itens.isEmpty) return const Text('Nenhum registro no período.');
    final maximo = itens.fold<num>(1, (max, m) =>
        math.max(max, math.max(_numero(m[widget.chaveA]), _numero(m[widget.chaveB]))));
    const tamanho = 6;
    final paginas = (itens.length / tamanho).ceil();
    final pagina = _pagina.clamp(0, paginas - 1).toInt();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(flex: 2, child: Text('Mês', style: Theme.of(context).textTheme.labelMedium)),
        Expanded(flex: 3, child: Text(widget.rotuloA, style: const TextStyle(color: _azul, fontWeight: FontWeight.w600))),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: Text(widget.rotuloB, style: const TextStyle(color: _verde, fontWeight: FontWeight.w600))),
      ]),
      const Divider(),
      for (final m in itens.skip(pagina * tamanho).take(tamanho))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(flex: 2, child: Text(m['mes'].toString(), style: Theme.of(context).textTheme.bodySmall)),
            Expanded(flex: 3, child: _MiniBarra(m[widget.chaveA], maximo, _azul)),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: _MiniBarra(m[widget.chaveB], maximo, _verde)),
          ]),
        ),
      if (paginas > 1)
        _Paginador(pagina: pagina, paginas: paginas,
          descricao: 'meses', onChanged: (v) => setState(() => _pagina = v)),
    ]);
  }
}

class _MiniBarra extends StatelessWidget {
  final Object? valor;
  final num maximo;
  final Color cor;
  const _MiniBarra(this.valor, this.maximo, this.cor);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor?.toString() ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 3),
      LinearProgressIndicator(
        value: (_numero(valor) / maximo).clamp(0.0, 1.0).toDouble(),
        minHeight: 5, color: cor, borderRadius: BorderRadius.circular(4),
      ),
    ],
  );
}

class _Paginador extends StatelessWidget {
  final int pagina, paginas;
  final String descricao;
  final ValueChanged<int> onChanged;
  const _Paginador({required this.pagina, required this.paginas,
    required this.descricao, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(children: [
    IconButton(
      tooltip: '$descricao anteriores',
      onPressed: pagina > 0 ? () => onChanged(pagina - 1) : null,
      icon: const Icon(Icons.chevron_left),
    ),
    Expanded(child: Text('${pagina + 1}/$paginas', textAlign: TextAlign.center)),
    IconButton(
      tooltip: 'Mais $descricao',
      onPressed: pagina + 1 < paginas ? () => onChanged(pagina + 1) : null,
      icon: const Icon(Icons.chevron_right),
    ),
  ]);
}

class _Localidades extends StatefulWidget {
  final Object? dados;
  const _Localidades(this.dados);
  @override
  State<_Localidades> createState() => _LocalidadesState();
}

class _LocalidadesState extends State<_Localidades> {
  int _pagina = 0;

  @override
  void didUpdateWidget(covariant _Localidades oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.dados, widget.dados)) _pagina = 0;
  }

  @override
  Widget build(BuildContext context) {
    final dados = widget.dados;
    final itens = (dados is Map ? dados.entries.toList() : <MapEntry>[])
      ..sort((a, b) => _numero(b.value).compareTo(_numero(a.value)));
    if (itens.isEmpty) return const Text('Nenhuma localidade registrada.');
    const tamanho = 5;
    final maximo = _numero(itens.first.value);
    final paginas = (itens.length / tamanho).ceil();
    final pagina = _pagina.clamp(0, paginas - 1).toInt();
    return Column(children: [
      for (final item in itens.skip(pagina * tamanho).take(tamanho))
        _Barra(item.key.toString(), item.value, maximo, _azul),
      if (paginas > 1)
        _Paginador(pagina: pagina, paginas: paginas,
          descricao: 'localidades', onChanged: (v) => setState(() => _pagina = v)),
    ]);
  }
}

class _FiltrosDashboard extends StatefulWidget {
  final Map<String, String> iniciais;
  const _FiltrosDashboard({required this.iniciais});
  @override
  State<_FiltrosDashboard> createState() => _FiltrosDashboardState();
}

class _FiltrosDashboardState extends State<_FiltrosDashboard> {
  late final TextEditingController _local;
  late String _especie;
  DateTimeRange? _periodo;

  @override
  void initState() {
    super.initState();
    _local = TextEditingController(text: widget.iniciais['localizacao'] ?? '');
    _especie = widget.iniciais['especie'] ?? '';
    final inicio = DateTime.tryParse(widget.iniciais['inicio'] ?? '');
    final fim = DateTime.tryParse(widget.iniciais['fim'] ?? '');
    if (inicio != null && fim != null && !inicio.isAfter(fim)) {
      _periodo = DateTimeRange(start: inicio, end: fim);
    }
  }

  @override
  void dispose() {
    _local.dispose();
    super.dispose();
  }

  String _dia(DateTime data) => data.toIso8601String().substring(0, 10);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Filtros do dashboard', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        DropdownButtonFormField<String>(
          key: ValueKey(_especie),
          initialValue: _especie,
          decoration: const InputDecoration(labelText: 'Espécie', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: '', child: Text('Todas')),
            DropdownMenuItem(value: 'Cachorro', child: Text('Cães')),
            DropdownMenuItem(value: 'Gato', child: Text('Gatos')),
            DropdownMenuItem(value: 'Outros', child: Text('Outros')),
          ],
          onChanged: (v) => setState(() => _especie = v ?? ''),
        ),
        const SizedBox(height: 12),
        TextField(controller: _local,
          decoration: const InputDecoration(labelText: 'Cidade / estado', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_month),
          label: Text(_periodo == null ? 'Selecionar período'
              : '${_dia(_periodo!.start)} a ${_dia(_periodo!.end)}'),
          onPressed: () async {
            final p = await showDateRangePicker(context: context,
              firstDate: DateTime(2000), lastDate: DateTime.now(), initialDateRange: _periodo);
            if (mounted && p != null) setState(() => _periodo = p);
          },
        ),
        TextButton(onPressed: () => setState(() {
          _periodo = null;
          _especie = '';
          _local.clear();
        }), child: const Text('Limpar filtros')),
        FilledButton(
          onPressed: () => Navigator.pop(context, <String, String>{
            if (_especie.isNotEmpty) 'especie': _especie,
            if (_local.text.trim().isNotEmpty) 'localizacao': _local.text.trim(),
            if (_periodo != null) 'inicio': _dia(_periodo!.start),
            if (_periodo != null) 'fim': _dia(_periodo!.end),
          }),
          child: const Text('Aplicar filtros'),
        ),
      ]),
    ),
  );
}
