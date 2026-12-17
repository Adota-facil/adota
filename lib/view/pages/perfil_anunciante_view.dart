import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/view/widgets/pet_card_widget.dart';
import 'package:adota_facil/view/widgets/avaliacoes_anunciante_widget.dart';
import 'package:flutter/material.dart';

class PerfilAnuncianteView extends StatefulWidget {
  final PetModel pet;
  final String nome;
  final int quantidadeAvaliacoes;
  final double mediaAvaliacao;
  final AdotaApiService api;
  final AnunciosPublicosReader? repositorio;

  const PerfilAnuncianteView({super.key, required this.pet, required this.nome,
    required this.quantidadeAvaliacoes, required this.mediaAvaliacao,
    this.api = const AdotaApiService(), this.repositorio});

  @override
  State<PerfilAnuncianteView> createState() => _PerfilAnuncianteViewState();
}

class _PerfilAnuncianteViewState extends State<PerfilAnuncianteView> {
  final _animais = <PetModel>[];
  Object? _cursor;
  late final AnunciosPublicosReader _repositorio = widget.repositorio ?? AnimalApiRepository(api: widget.api);
  bool _mais = true, _carregando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool reiniciar = false}) async {
    if (_carregando || (!_mais && !reiniciar)) return;
    setState(() { _carregando = true; _erro = null; });
    try {
      final pagina = await _repositorio.buscarPublicosPorAnunciante(widget.pet.anuncianteId, cursor: reiniciar ? null : _cursor);
      final itens = pagina.animais;
      if (!mounted) return;
      setState(() {
        if (reiniciar) _animais.clear();
        final ids = _animais.map((p) => p.id).toSet();
        _animais.addAll(itens.where((p) => ids.add(p.id)));
        _cursor = pagina.cursor;
        _mais = pagina.temMais;
      });
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível carregar os anúncios.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(title: const Text('Perfil do anunciante')),
    body: SafeArea(top: false, child: RefreshIndicator(
      onRefresh: () => _carregar(reiniciar: true),
      child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
        SliverPadding(padding: const EdgeInsets.all(16), sliver: SliverToBoxAdapter(
          child: Column(children: [
            const CircleAvatar(radius: 34, child: Icon(Icons.person_outline, size: 36)),
            const SizedBox(height: 12),
            Text(widget.nome, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            if (widget.pet.localizacao.isNotEmpty)
              Text(widget.pet.localizacao, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('★ ${widget.mediaAvaliacao.toStringAsFixed(1)} (${widget.quantidadeAvaliacoes} avaliações)'),
            if (widget.pet.anuncianteId.isNotEmpty) AvaliacoesAnuncianteWidget(anuncianteId: widget.pet.anuncianteId, api: widget.api, inicialmenteAberto: true),
            const SizedBox(height: 24),
            Align(alignment: Alignment.centerLeft, child: Text('Animais disponíveis para adoção',
              style: Theme.of(context).textTheme.titleMedium)),
          ]),
        )),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 210,
            mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .68),
          itemCount: _animais.length,
          itemBuilder: (_, i) => PetCardWidget(pet: _animais[i]),
        )),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          if (_carregando) const CircularProgressIndicator(),
          if (_erro != null) Text(_erro!),
          if (!_carregando && _erro != null)
            TextButton(onPressed: () => _carregar(), child: const Text('Tentar novamente')),
          if (!_carregando && _erro == null && _mais)
            OutlinedButton(onPressed: () => _carregar(), child: const Text('Carregar mais animais')),
          if (!_carregando && _erro == null && !_mais && _animais.isEmpty)
            const Text('Nenhum animal disponível no momento.'),
        ]))),
      ]),
    )),
  );
}
