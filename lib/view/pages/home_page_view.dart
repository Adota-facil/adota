import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/services/adota_api_service.dart';
import 'package:adota_facil/view/pages/curiosidades_view.dart';
import 'package:adota_facil/view/widgets/CarouselSlider_widget.dart';
import 'package:adota_facil/view/widgets/avatar_animais_widget.dart';
import 'package:adota_facil/view/widgets/pet_card_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';


const List<String> _bannersPromocionais = ["assets/image/image 20.png"];
const List<String> _bannersSecundarios = ["assets/image/Rectangle 30.png"];

class HomePageView extends StatefulWidget {
  final AdotaApiService api;
  final ValueChanged<String>? onCategoriaSelecionada;
  final VoidCallback? onAdoteAgora;
  final VoidCallback? onAnunciarPet;

  const HomePageView({
    super.key,
    this.api = const AdotaApiService(),
    this.onCategoriaSelecionada,
    this.onAdoteAgora,
    this.onAnunciarPet,
  });

  @override
  State<HomePageView> createState() => _HomePageViewState();
}

class _HomePageViewState extends State<HomePageView> {
  Map<String, List<String>> _banners = {};

  @override
  void initState() {
    super.initState();
    _carregarBanners();
  }

  Future<void> _carregarBanners() async {
    try {
      final dados = await widget.api.solicitar('/carrosseis', autenticado: false);
      final banners = <String, List<String>>{};
      for (final grupo in ['principal', 'secundario']) {
        final itens = dados[grupo] as List;
        banners[grupo] = itens.whereType<Map>().map((item) => item['url'])
          .whereType<String>().where((url) {
            final uri = Uri.tryParse(url);
            return uri?.scheme == 'https' && uri?.host == 'res.cloudinary.com';
          }).take(8).toList();
      }
      if (mounted) setState(() => _banners = banners);
    } catch (_) {
      // Preserve the last successful banners or bundled defaults.
    }
  }

  List<String> _imagens(String grupo, List<String> padrao) =>
      _banners[grupo]?.isNotEmpty == true ? _banners[grupo]! : padrao;

  Widget _imagem(String caminho, Widget Function(BuildContext, Object, StackTrace?) erro) =>
      caminho.startsWith('https://')
        ? Image.network(caminho, fit: BoxFit.cover, width: double.infinity, errorBuilder: erro)
        : Image.asset(caminho, fit: BoxFit.cover, width: double.infinity, errorBuilder: erro);

  @override
  Widget build(BuildContext context) {
    final controller = context.read<HomeController>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        onRefresh: () async { await Future.wait([controller.carregarAnimais(), _carregarBanners()]); },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                CarouselSliderWidget(
                  key: ValueKey(_imagens("principal", _bannersPromocionais).join("|")),
                  altura: 280,
                  items: _imagens("principal", _bannersPromocionais).map((caminho) {
                    return _imagem(
                      caminho, (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFF4998E5),
                          alignment: Alignment.center,
                          child: const Text(
                            'Adote um pet e mude uma vida ❤',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(child: _AcaoInicial(titulo: 'Adote agora', icone: Icons.favorite, cor: const Color(0xFF4998E5), onPressed: widget.onAdoteAgora)),
                      const SizedBox(width: 8),
                      Expanded(child: _AcaoInicial(titulo: 'Anunciar Pet', icone: Icons.pets, cor: const Color(0xFFFEAA62), onPressed: widget.onAnunciarPet)),
                    ]),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
              child: CarouselSliderWidget(
                key: ValueKey(_imagens("secundario", _bannersSecundarios).join("|")),
                altura: 200,
                items: _imagens("secundario", _bannersSecundarios).map((caminho) {
                  return _imagem(
                    caminho, (context, error, stackTrace) {
                      return Container(
                        color: const Color(0xFFFEAA62),
                        alignment: Alignment.center,
                        child: const Text(
                          'Espaço pra banner/parceiros',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('Buscar por Categoria', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4998E5), fontSize: 25)),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: MediaQuery.of(context).size.width,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    AvatarAnimais(
                      onPressed: () {
                        widget.onCategoriaSelecionada?.call("Cachorro");
                      },
                      iconeSvg: 'assets/image/lucide_dog.svg',
                      nome: "Cachorro",
                    ),
                    AvatarAnimais(
                      onPressed: () {
                        widget.onCategoriaSelecionada?.call("Gato");
                      },
                      iconeSvg: 'assets/image/Group.svg',
                      nome: "Gatos",
                    ),
                    AvatarAnimais(
                      onPressed: () {
                        widget.onCategoriaSelecionada?.call("Outros");
                      },
                      iconeSvg: "assets/image/material-symbols_add.svg",
                      nome: "Outros",
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 20),
              child: const Text(
                "Últimos adicionados",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4998E5),
                  fontSize: 25,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Consumer<HomeController>(builder: (_, atual, _) => _ListaDePets(controller: atual)),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 20, right: 20),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CuriosidadesView(),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_awesome, size: 20),
                label: const Text("Adoção responsável"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4998E5),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      ),
    );
  }
}

class _ListaDePets extends StatelessWidget {
  final HomeController controller;
  const _ListaDePets({required this.controller});
  @override
  build(BuildContext context) {
    if (controller.carregando && controller.animais.isEmpty) {
      return const _CatalogoSkeleton();
    }
    if (controller.erro != null && controller.animais.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Column(
            children: [
              Text(controller.erro!),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => controller.carregarAnimais(),
                child: const Text("Tentar novamente"),
              ),
            ],
          ),
        ),
      );
    }
    if (controller.animais.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text("Nenhum pet encontrado.")),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.exibindoCache || controller.erro != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(controller.carregando
                    ? 'Atualizando anúncios…'
                    : 'Exibindo a última consulta. A disponibilidade pode ter mudado.')),
                if (!controller.carregando)
                  IconButton(
                    tooltip: 'Atualizar catálogo',
                    onPressed: controller.carregarAnimais,
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
          ),
        if (controller.carregando) const LinearProgressIndicator(),
        SizedBox(
          height: 260,
          child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: controller.animais.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          return SizedBox(
            width: 170,
            child: PetCardWidget(
              pet: controller.animais[index],
              permitirDetalhes: !controller.exibindoCache,
            ),
          );
        },
      ),
    ),
      ],
    );
  }
}

class _CatalogoSkeleton extends StatelessWidget {
  const _CatalogoSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando animais',
    child: Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text('Buscando animais disponíveis…'),
        ),
        SizedBox(
          height: 260,
          child: ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => Container(
              width: 170,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0xFFF0F2F5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Container(decoration: BoxDecoration(
                    color: const Color(0xFFE0E4EA),
                    borderRadius: BorderRadius.circular(12),
                  ))),
                  const SizedBox(height: 12),
                  Container(height: 14, width: 110, color: const Color(0xFFE0E4EA)),
                  const SizedBox(height: 8),
                  Container(height: 12, width: 80, color: const Color(0xFFE0E4EA)),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _AcaoInicial extends StatelessWidget {
  final String titulo;
  final IconData icone;
  final Color cor;
  final VoidCallback? onPressed;
  const _AcaoInicial({required this.titulo, required this.icone, required this.cor, this.onPressed});
  @override
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: onPressed,
    style: ElevatedButton.styleFrom(backgroundColor: cor, foregroundColor: Colors.white, elevation: 4, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Flexible(child: Text(titulo, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
      const SizedBox(width: 4),
      Icon(icone, size: 18),
    ]),
  );
}
