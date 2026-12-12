import 'package:adota_facil/controllers/pesquisa_animal_controller.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:adota_facil/view/constants/pet_constantes.dart';
import 'package:adota_facil/view/widgets/pet_card_widget.dart';
import 'package:flutter/material.dart';

class SearchPageView extends StatefulWidget {
  final String? categoriaInicial;
  final bool mostrarNavegacao;
  final bool ativa;
  final PesquisaAnimalRepository? repositorio;
  const SearchPageView({super.key, this.categoriaInicial, this.mostrarNavegacao = false, this.ativa = true, this.repositorio});
  @override
  State<SearchPageView> createState() => _SearchPageViewState();
}

class _SearchPageViewState extends State<SearchPageView> {
  late final _controller = PesquisaAnimalController(widget.repositorio ?? PesquisaAnimalRepository());
  final _termo = TextEditingController();
  final _raca = TextEditingController();
  final _idade = TextEditingController();
  final _regiao = TextEditingController();
  String _categoria = '';
  bool _iniciada = false;

  @override
  void initState() {
    super.initState();
    _categoria = PetConstantes.especies.contains(widget.categoriaInicial) ? widget.categoriaInicial! : '';
    if (widget.ativa) _pesquisar();
  }

  @override
  void didUpdateWidget(SearchPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ativa && !_iniciada) _pesquisar();
  }

  Future<void> _pesquisar() async {
    _iniciada = true;
    await _controller.pesquisar(FiltroPesquisaAnimal(
    termo: _termo.text, categoria: _categoria, raca: _raca.text, idade: _idade.text, regiao: _regiao.text,
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final c in [_termo,_raca,_idade,_regiao]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _filtros() async {
    final raca = TextEditingController(text:_raca.text);
    final idade = TextEditingController(text:_idade.text);
    final regiao = TextEditingController(text:_regiao.text);
    var categoria = _categoria;
    final aplicar = await showModalBottomSheet<bool>(context:context,isScrollControlled:true,builder:(context)=>StatefulBuilder(
      builder:(context,atualizar)=>SafeArea(child:Padding(
        padding:EdgeInsets.fromLTRB(20,20,20,20+MediaQuery.of(context).viewInsets.bottom),
        child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          const Text('Filtrar animais',style:TextStyle(fontWeight:FontWeight.bold,fontSize:20)),
          DropdownButtonFormField<String>(
            key:ValueKey(categoria),
            initialValue:categoria,
            decoration:const InputDecoration(labelText:'Espécie'),
            items:[const DropdownMenuItem(value:'',child:Text('Todas')),...PetConstantes.especies.map((s)=>DropdownMenuItem(value:s,child:Text(s)))],
            onChanged:(v)=>atualizar(()=>categoria=v??''),
          ),
          TextField(controller:raca,decoration:const InputDecoration(labelText:'Raça')),
          TextField(controller:idade,decoration:const InputDecoration(labelText:'Idade')),
          TextField(controller:regiao,decoration:const InputDecoration(labelText:'Cidade / estado')),
          const SizedBox(height:16),
          Wrap(spacing:12,children:[
            OutlinedButton(onPressed:(){categoria='';raca.clear();idade.clear();regiao.clear();atualizar((){});},child:const Text('Limpar')),
            FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Aplicar filtros')),
          ]),
        ])),
      )),
    ));
    final valores=[raca.text,idade.text,regiao.text];
    raca.dispose();idade.dispose();regiao.dispose();
    if (!mounted || aplicar != true) return;
    setState(() { _categoria=categoria; _raca.text=valores[0];_idade.text=valores[1];_regiao.text=valores[2]; });
    await _pesquisar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.white, body:AnimatedBuilder(animation:_controller,builder:(context,_)=>Padding(
    padding: EdgeInsets.fromLTRB(20, 10, 20, widget.mostrarNavegacao ? 92 : 0),
    child:Column(children:[
      TextField(controller:_termo,textInputAction:TextInputAction.search,onSubmitted:(_)=>_pesquisar(),decoration:InputDecoration(
        hintText:'Pesquisar animais...',
        prefixIcon:const Icon(Icons.search),
        suffixIcon:IconButton(icon:const Icon(Icons.search),onPressed:_pesquisar),
        filled:true,fillColor:Colors.white,
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:const BorderSide(color: Color(0xFFD8DDE3))),
        enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:const BorderSide(color: Color(0xFFD8DDE3))),
      )),
      Wrap(spacing:8,children:[
        TextButton.icon(onPressed:_filtros,icon:const Icon(Icons.tune),label:const Text('Filtros')),
        TextButton(onPressed:(){_termo.clear();_pesquisar();},child:const Text('Limpar busca')),
      ]),
      if (_categoria.isNotEmpty) Text('Espécie: $_categoria'),
      if (_controller.erro != null) Text(_controller.erro!,style:const TextStyle(color:Colors.red)),
      if (_controller.exibindoCache)
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Resultados provisórios da última consulta. Aguarde a confirmação da disponibilidade.')),
      if (_controller.carregando && _controller.animais.isNotEmpty) const LinearProgressIndicator(),
      Expanded(child: _controller.animais.isEmpty ? Center(child: !_iniciada || _controller.carregando
        ? const Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Pesquisando...')])
        : Text(_controller.temMais ? 'Nenhum resultado neste lote. Continue a pesquisa.' : 'Nenhum animal disponível encontrado.'))
        : RefreshIndicator(onRefresh: _pesquisar, child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding:const EdgeInsets.only(bottom:16),
        gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:0.68),
        itemCount:_controller.animais.length,itemBuilder:(context,i)=>PetCardWidget(pet:_controller.animais[i], permitirDetalhes: !_controller.exibindoCache),
      ))),
      if (_iniciada && _controller.temMais && !_controller.carregando)
        OutlinedButton(onPressed:_controller.carregarMais,child:Text(_controller.erro != null ? 'Tentar novamente' : 'Pesquisar mais anúncios')),
    ]),
  )));
}
