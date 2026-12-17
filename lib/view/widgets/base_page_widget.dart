import 'package:adota_facil/view/pages/cadastro_pet_view.dart';
import 'package:adota_facil/controllers/home_controller.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:provider/provider.dart';
import 'package:adota_facil/view/pages/config_view.dart';
import 'package:adota_facil/view/pages/home_page_view.dart';
import 'package:adota_facil/view/pages/perfil_usuario_view.dart';
import 'package:adota_facil/view/pages/search_page_view.dart';
import 'package:adota_facil/view/widgets/appBar_Widget.dart';
import 'package:adota_facil/view/widgets/custom_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:adota_facil/services/cache_catalogo.dart';

class BasePageView extends StatefulWidget {
  final PesquisaAnimalRepository? pesquisa;
  const BasePageView({super.key, this.pesquisa});

  @override
  State<BasePageView> createState() => _BasePageViewState();
}

class _BasePageViewState extends State<BasePageView> {
  static const double _limiarParaAlternar = 8.0;

  int _currentIndex = 0;
  int _versaoPaginaPets = 0;
  DateTime _ultimaAtualizacaoInicio = DateTime.now();
  bool _mudancaNavAgendada = false;
  int _versaoPaginaAnunciarPet = 0;
  String? _categoriaPesquisaInicial;
  final PageController _pageController = PageController();
  bool _mostrarNav = true;
  double _deltaAcumulado = 0;

  final List<String> _titulosAppBar = [
    "Adota Fácil",
    "Pets",
    "Novo Pet:",
    "Meu Perfil",
    "Config.",
  ];

  void _onPageChanged(int index) {
    if (!mounted || index == _currentIndex) return;
    final saiuDaPaginaDeAnunciarPet = _currentIndex == 2 && index != 2;

    setState(() {
      _currentIndex = index;
      _mostrarNav = true;
      _deltaAcumulado = 0;

      if (saiuDaPaginaDeAnunciarPet) {
        _versaoPaginaAnunciarPet++;
      }
    });
    if (index == 0) {
      final home = context.read<HomeController>();
      final agora = DateTime.now();
      if (!home.carregando && agora.difference(_ultimaAtualizacaoInicio) >= const Duration(minutes: 2)) {
        _ultimaAtualizacaoInicio = agora;
        home.carregarAnimais();
      }
    }
  }

  void _onBottomNavTap(int index) {
    if (!_pageController.hasClients || index == _currentIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if ((index - _currentIndex).abs() > 1) {
      _pageController.jumpToPage(index);
      _onPageChanged(index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
    );
  }

  void _alternarNav(bool mostrar) {
    if (_mudancaNavAgendada) return;
    _mudancaNavAgendada = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mudancaNavAgendada = false;
      if (mounted && _mostrarNav != mostrar) setState(() => _mostrarNav = mostrar);
    });
  }

  bool _aoRolar(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.horizontal) {
      if (notification.depth == 0 && notification is ScrollEndNotification) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_pageController.hasClients || _pageController.position.isScrollingNotifier.value) return;
          final pagina = _pageController.page?.round();
          if (pagina != null) _onPageChanged(pagina);
        });
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      if (delta * _deltaAcumulado < 0) _deltaAcumulado = 0;
      _deltaAcumulado += delta;

      if (_deltaAcumulado > _limiarParaAlternar && _mostrarNav) {
        _alternarNav(false);
        _deltaAcumulado = 0;
      } else if (_deltaAcumulado < -_limiarParaAlternar && !_mostrarNav) {
        _alternarNav(true);
        _deltaAcumulado = 0;
      }
    } else if (notification is ScrollEndNotification) {
      _deltaAcumulado = 0;
    }

    return false;
  }

  @override
  void initState() {
    super.initState();
    CacheCatalogo.alteracaoCatalogo.addListener(_catalogoAlterado);
  }

  void _catalogoAlterado() {
    if (!mounted) return;
    setState(() => _versaoPaginaPets++);
    _ultimaAtualizacaoInicio = DateTime.now();
    context.read<HomeController>().invalidarCatalogo();
  }

  @override
  void dispose() {
    CacheCatalogo.alteracaoCatalogo.removeListener(_catalogoAlterado);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mostrarNav = _mostrarNav && MediaQuery.viewInsetsOf(context).bottom == 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        systemNavigationBarColor: Colors.white,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppbarWidget(
        leadingName: _titulosAppBar[_currentIndex],
      ),
      body: SafeArea(
        top: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: _aoRolar,
          child: PageView(
            controller: _pageController,
            children: [
              _PaginaPreservada(child: HomePageView(
                onAdoteAgora: () {
                  setState(() { _categoriaPesquisaInicial = null; _versaoPaginaPets++; });
                  _onBottomNavTap(1);
                },
                onAnunciarPet: () => _onBottomNavTap(2),
                onCategoriaSelecionada: (categoria) {
                  setState(() { _categoriaPesquisaInicial = categoria; _versaoPaginaPets++; });
                  _onBottomNavTap(1);
                },
              )),
              _PaginaPreservada(child: SearchPageView(
                key: ValueKey(_versaoPaginaPets),
                categoriaInicial: _categoriaPesquisaInicial,
                ativa: _currentIndex == 1,
                repositorio: widget.pesquisa,
              )),
              CadastroPetView(key: ValueKey(_versaoPaginaAnunciarPet)),
              const _PaginaPreservada(child: PerfilUsuarioView()),
              const _PaginaPreservada(child: ConfigView()),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: IgnorePointer(
          ignoring: !mostrarNav,
          child: ExcludeSemantics(
            excluding: !mostrarNav,
            child: ClipRect(
              child: AnimatedAlign(
                alignment: Alignment.topCenter,
                heightFactor: mostrarNav ? 1 : 0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: CustomBottomNav(currentIndex: _currentIndex, onTap: _onBottomNavTap),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _PaginaPreservada extends StatefulWidget {
  final Widget child;
  const _PaginaPreservada({required this.child});

  @override
  State<_PaginaPreservada> createState() => _PaginaPreservadaState();
}

class _PaginaPreservadaState extends State<_PaginaPreservada> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
