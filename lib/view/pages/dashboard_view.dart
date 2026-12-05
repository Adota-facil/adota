import 'package:adota_facil/controllers/dashboard_controller.dart';
import 'package:adota_facil/models/repositories/dashboard_repository.dart';
import 'package:flutter/material.dart';
import 'package:adota_facil/services/relatorio_dashboard_service.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});
  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  final _controller = DashboardController(DashboardRepository());
  final _local = TextEditingController();
  String _especie = '';
  DateTimeRange? _periodo;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  String _dia(DateTime d) => d.toIso8601String().substring(0, 10);
  Future<void> _carregar() => _controller.carregar(filtros: {
    if (_especie.isNotEmpty) 'especie': _especie,
    if (_local.text.trim().isNotEmpty) 'localizacao': _local.text.trim(),
    if (_periodo != null) 'inicio': _dia(_periodo!.start),
    if (_periodo != null) 'fim': _dia(_periodo!.end),
  });

  @override
  void dispose() {
    _controller.dispose();
    _local.dispose();
    super.dispose();
  }

  Widget _indicador(String titulo, Object? valor) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo),
        Text(valor?.toString() ?? '—', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF4998E5))),
      ]),
    ),
  );

  Widget _barra(String titulo, num valor, num total, Color cor) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$titulo: $valor'),
      LinearProgressIndicator(value: total <= 0 ? 0 : (valor / total).clamp(0.0, 1.0).toDouble(), color: cor),
    ]),
  );

  Future<void> _exportar(bool pdf, Map<String,dynamic> dados) async {
    try {
      final servico = RelatorioDashboardService();
      if (pdf) {
        await servico.compartilharPdf(dados, _controller.filtrosAplicados);
      } else {
        await servico.compartilharCsv(dados, _controller.filtrosAplicados);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível exportar o relatório.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Painel administrativo')),
    body: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final dados = _controller.dados;
        return RefreshIndicator(
          onRefresh: _carregar,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey(_especie),
                initialValue: _especie,
                decoration: const InputDecoration(labelText: 'Espécie'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Todas')),
                  DropdownMenuItem(value: 'Cachorro', child: Text('Cães')),
                  DropdownMenuItem(value: 'Gato', child: Text('Gatos')),
                  DropdownMenuItem(value: 'Outros', child: Text('Outros')),
                ],
                onChanged: _controller.carregando ? null : (v) => setState(() => _especie = v ?? ''),
              ),
              TextField(controller: _local, decoration: const InputDecoration(labelText: 'Cidade / estado')),
              TextButton.icon(
                icon: const Icon(Icons.calendar_month),
                label: Text(_periodo == null ? 'Selecionar período' : '${_dia(_periodo!.start)} a ${_dia(_periodo!.end)}'),
                onPressed: () async {
                  final p = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime.now(), initialDateRange: _periodo);
                  if (mounted && p != null) setState(() => _periodo = p);
                },
              ),
              TextButton(onPressed: () => setState(() { _periodo = null; _especie = ''; _local.clear(); }), child: const Text('Limpar filtros')),
              FilledButton(onPressed: _controller.carregando ? null : _carregar, child: const Text('Consultar')),
              if (_controller.carregando) const Center(child: CircularProgressIndicator()),
              if (_controller.erro != null) Text(_controller.erro!, style: const TextStyle(color: Colors.red)),
              if (dados != null) ...[
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: _controller.carregando ? null : () => _exportar(true, dados), icon: const Icon(Icons.picture_as_pdf), label: const Text('Exportar PDF')),
                  OutlinedButton.icon(onPressed: _controller.carregando ? null : () => _exportar(false, dados), icon: const Icon(Icons.table_chart), label: const Text('Exportar CSV')),
                ]),
                const SizedBox(height: 16),
                const Text('Animais no período de cadastro', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final item in <String,String>{
                  'totalAnimais':'Cadastrados (histórico)', 'adotados':'Adotados', 'disponiveis':'Disponíveis', 'arquivados':'Arquivados sem adoção',
                  'caes':'Cães', 'gatos':'Gatos', 'outros':'Outros', 'taxaAdocao':'Taxa de adoção (%)',
                  'vacinados':'Vacinados', 'castrados':'Castrados', 'machos':'Machos', 'femeas':'Fêmeas', 'aguardando90Dias':'Aguardando há 90 dias',
                  'tempoMedioDias':'Tempo médio até adoção (dias)', 'adocoesSemData':'Adoções sem data registrada'
                }.entries) _indicador(item.value, dados[item.key]),
                const Text('Distribuição por espécie', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final item in {'caes':'Cães','gatos':'Gatos','outros':'Outros'}.entries)
                  _barra(item.value, (dados[item.key] as num?) ?? 0, (dados['totalAnimais'] as num?) ?? 0, Colors.blue),
                const SizedBox(height: 20),
                const Text('Evolução mensal (data de cada evento)', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final m in (dados['mensal'] as List? ?? []))
                  Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m['mes'].toString()),
                    _barra('Cadastros', m['cadastrados'] as num, (m['cadastrados'] as num) + (m['adotados'] as num), Colors.blue),
                    _barra('Adoções', m['adotados'] as num, (m['cadastrados'] as num) + (m['adotados'] as num), Colors.green),
                  ]))),
                const Text('Histórico de transições (desde a ativação do registro)', style: TextStyle(fontWeight: FontWeight.bold)),
                const Text('Adoções e reaberturas registradas. Filtros de espécie e período se aplicam; localização não.'),
                for (final m in (dados['transicoes'] as List? ?? []))
                  ListTile(title: Text(m['mes'].toString()), subtitle: Text('Adoções: ${m['adocoes']} | Reaberturas: ${m['reaberturas']}')),
                const Text('Localidades', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final item in (dados['localidades'] as Map? ?? {}).entries) ListTile(title: Text(item.key.toString()), trailing: Text(item.value.toString())),
                const Text('Indicadores globais (sem filtros)', style: TextStyle(fontWeight: FontWeight.bold)),
                _indicador('Usuários', dados['usuarios']),
                _indicador('Anunciantes', dados['anunciantes']),
                _indicador('ONGs', dados['ongs']),
                _indicador('Solicitações', dados['solicitacoes']),
                _indicador('Solicitações pendentes', dados['solicitacoesPendentes']),
              ],
            ],
          ),
        );
      },
    ),
  );
}
