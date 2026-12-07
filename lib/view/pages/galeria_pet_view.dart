import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/view/widgets/pet_image_widget.dart';
import 'package:flutter/material.dart';

typedef FotoPet = ({String url, String base64});

List<FotoPet> fotosDoPet(PetModel pet) {
  final fotos = <FotoPet>[];
  void adicionar(String url, String base64) {
    if (url.trim().isEmpty && base64.trim().isEmpty) return;
    if (!fotos.any((f) => f.url == url && f.base64 == base64)) {
      fotos.add((url: url, base64: base64));
    }
  }
  // Preferir URLs migradas; base64 é apenas o formato legado.
  if (pet.fotoUrl.trim().isNotEmpty || pet.fotos.any((f) => f.trim().isNotEmpty)) {
    adicionar(pet.fotoUrl, '');
    for (final f in pet.fotos) { adicionar(f, ''); }
  } else {
    adicionar('', pet.fotoBase64);
    for (final f in pet.fotosBase64) { adicionar('', f); }
  }
  return fotos;
}

void abrirGaleriaPet(BuildContext context, PetModel pet, {int inicial = 0}) {
  final fotos = fotosDoPet(pet);
  if (fotos.isEmpty) return;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => GaleriaPetView(
    nome: pet.nome, fotos: fotos, inicial: inicial,
  )));
}

class GaleriaPetView extends StatefulWidget {
  final String nome;
  final List<FotoPet> fotos;
  final int inicial;
  const GaleriaPetView({super.key, required this.nome, required this.fotos, this.inicial = 0});

  @override
  State<GaleriaPetView> createState() => _GaleriaPetViewState();
}

class _GaleriaPetViewState extends State<GaleriaPetView> {
  late int _indice = widget.inicial.clamp(0, widget.fotos.length - 1).toInt();
  late final _pagina = PageController(initialPage: _indice);
  @override
  void dispose() { _pagina.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
      title: Text('${widget.nome} • ${_indice + 1}/${widget.fotos.length}')),
    body: SafeArea(child: Column(children: [
      Expanded(child: PageView.builder(
        controller: _pagina,
        itemCount: widget.fotos.length,
        onPageChanged: (i) => setState(() => _indice = i),
        itemBuilder: (_, i) => LayoutBuilder(builder: (context, limites) => InteractiveViewer(
          minScale: 1, maxScale: 4,
          child: Center(child: PetImageWidget(cachePublica: true,
            fotoUrl: widget.fotos[i].url, fotoBase64: widget.fotos[i].base64,
            width: limites.maxWidth, height: limites.maxHeight, fit: BoxFit.contain,
          )),
        )),
      )),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(tooltip: 'Foto anterior', color: Colors.white,
          onPressed: _indice == 0 ? null : () => _pagina.previousPage(duration: const Duration(milliseconds: 180), curve: Curves.easeOut),
          icon: const Icon(Icons.chevron_left)),
        const Flexible(child: Text('Use dois dedos para ampliar', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))),
        IconButton(tooltip: 'Próxima foto', color: Colors.white,
          onPressed: _indice + 1 == widget.fotos.length ? null : () => _pagina.nextPage(duration: const Duration(milliseconds: 180), curve: Curves.easeOut),
          icon: const Icon(Icons.chevron_right)),
      ]),
    ])),
  );
}
