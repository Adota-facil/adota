import 'package:adota_facil/view/pages/cadastro_pet_view.dart';
import 'package:adota_facil/view/pages/config_view.dart';
import 'package:adota_facil/view/pages/home_page_view.dart';
import 'package:adota_facil/view/pages/perfil_usuario_view.dart';
import 'package:adota_facil/view/pages/search_page_view.dart';
import 'package:adota_facil/view/widgets/appBar_Widget.dart';
import 'package:adota_facil/view/widgets/custom_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BasePageView extends StatefulWidget {
  const BasePageView({super.key});

  @override
  State<BasePageView> createState() => _BasePageViewState();
}

class _BasePageViewState extends State<BasePageView> {
  static const double _limiarParaAlternar = 8.0;

  int _currentIndex = 0;
  int _versaoPaginaPets = 0;
  int _versaoPaginaAnunciarPet = 0;
  String? _categoriaPesquisaInicial;
  final PageController _pageController = PageController();
  bool _mostrarNav = true;
  double _deltaAcumulado = 0;

  final List<String> _titulosAppBar = [
    "Adota Pet",
    "Pets",
    "Novo Pet:",
    "Meu Perfil",
    "Config.",
  ];

  void _onPageChanged(int index) {
    final saiuDaPaginaDePets = _currentIndex == 1 && index != 1;
    final saiuDaPaginaDeAnunciarPet = _currentIndex == 2 && index != 2;

    setState(() {
      _currentIndex = index;
      _mostrarNav = true;
      _deltaAcumulado = 0;

      if (saiuDaPaginaDePets) {
        _categoriaPesquisaInicial = null;
        _versaoPaginaPets++;
      }

      if (saiuDaPaginaDeAnunciarPet) {
        _versaoPaginaAnunciarPet++;
      }
    });
  }

  void _onBottomNavTap(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  bool _aoRolar(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.horizontal) {
      if (notification.depth == 0 && notification is ScrollEndNotification) {
        final pagina = _pageController.page?.round();
        if (pagina != null && pagina != _currentIndex) _onPageChanged(pagina);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      if (delta * _deltaAcumulado < 0) _deltaAcumulado = 0;
      _deltaAcumulado += delta;

      if (_deltaAcumulado > _limiarParaAlternar && _mostrarNav) {
        setState(() => _mostrarNav = false);
        _deltaAcumulado = 0;
      } else if (_deltaAcumulado < -_limiarParaAlternar && !_mostrarNav) {
        setState(() => _mostrarNav = true);
        _deltaAcumulado = 0;
      }
    } else if (notification is ScrollEndNotification) {
      _deltaAcumulado = 0;
    }

    return false;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fundo = _currentIndex == 1
        ? Theme.of(context).scaffoldBackgroundColor
        : Colors.white;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: _mostrarNav
            ? CustomBottomNav.corDeFundo
            : fundo,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: fundo,
        appBar: AppbarWidget(leadingName: _titulosAppBar[_currentIndex]),
        body: NotificationListener<ScrollNotification>(
          onNotification: _aoRolar,
          child: PageView(
            controller: _pageController,
            children: [
              HomePageView(
                onAdoteAgora: () {
                  setState(() => _categoriaPesquisaInicial = null);
                  _onBottomNavTap(1);
                },
                onAnunciarPet: () => _onBottomNavTap(2),
                onCategoriaSelecionada: (categoria) {
                  setState(() => _categoriaPesquisaInicial = categoria);
                  _onBottomNavTap(1);
                },
              ),
              SearchPageView(
                key: ValueKey('$_categoriaPesquisaInicial-$_versaoPaginaPets'),
                categoriaInicial: _categoriaPesquisaInicial,
                ativa: _currentIndex == 1,
              ),
              CadastroPetView(key: ValueKey(_versaoPaginaAnunciarPet)),
              const PerfilUsuarioView(),
              const ConfigView(),
            ],
          ),
        ),
        bottomNavigationBar: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).bottom),
            IgnorePointer(
              ignoring: !_mostrarNav,
              child: ExcludeSemantics(
                excluding: !_mostrarNav,
                child: ClipRect(
                  child: AnimatedAlign(
                    alignment: Alignment.topCenter,
                    heightFactor: _mostrarNav ? 1 : 0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    child: CustomBottomNav(
                      currentIndex: _currentIndex,
                      onTap: _onBottomNavTap,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
