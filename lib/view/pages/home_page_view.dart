import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/view/pages/curiosidades_view.dart';
import 'package:adota_facil/view/widgets/CarouselSlider_widget.dart';
import 'package:adota_facil/view/widgets/avatar_animais_widget.dart';
import 'package:adota_facil/view/widgets/pet_card_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';


const List<String> _bannersPromocionais = ["assets/image/image 20.png"];
const List<String> _bannersSecundarios = ["assets/image/Rectangle 30.png"];

class HomePageView extends StatelessWidget {
  final ValueChanged<String>? onCategoriaSelecionada;
  final VoidCallback? onAdoteAgora;
  final VoidCallback? onAnunciarPet;

  const HomePageView({
    super.key,
    this.onCategoriaSelecionada,
    this.onAdoteAgora,
    this.onAnunciarPet,
  });

  @override
  Widget build(BuildContext context) {
    final controller = context.read<HomeController>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        onRefresh: controller.carregarAnimais,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CarouselSliderWidget(
                  altura: 280,
                  items: _bannersPromocionais.map((caminho) {
                    return Image.asset(
                      caminho,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorBuilder: (context, error, stackTrace) {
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
                Positioned(
                  bottom: -20,
                  left: 0,
                  right: 0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(child: _AcaoInicial(titulo: 'Adote agora', icone: Icons.favorite, cor: const Color(0xFF4998E5), onPressed: onAdoteAgora)),
                      const SizedBox(width: 8),
                      Expanded(child: _AcaoInicial(titulo: 'Anunciar Pet', icone: Icons.pets, cor: const Color(0xFFFEAA62), onPressed: onAnunciarPet)),
                    ]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
              child: CarouselSliderWidget(
                altura: 200,
                items: _bannersSecundarios.map((caminho) {
                  return Image.asset(
                    caminho,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (context, error, stackTrace) {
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
                        onCategoriaSelecionada?.call("Cachorro");
                      },
                      iconeSvg: 'assets/image/lucide_dog.svg',
                      nome: "Cachorro",
                    ),
                    AvatarAnimais(
                      onPressed: () {
                        onCategoriaSelecionada?.call("Gato");
                      },
                      iconeSvg: 'assets/image/Group.svg',
                      nome: "Gatos",
                    ),
                    AvatarAnimais(
                      onPressed: () {
                        onCategoriaSelecionada?.call("Outros");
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
