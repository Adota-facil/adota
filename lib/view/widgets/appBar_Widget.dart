import 'package:adota_facil/controllers/notificacao_controller.dart';
import 'package:adota_facil/view/widgets/avatar_icon.dart';
import 'package:adota_facil/view/widgets/notificacoes_sheet.dart';
import 'package:adota_facil/view/pages/pet_notificacao_view.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AppbarWidget extends StatelessWidget implements PreferredSizeWidget {
  final String leadingName;
  final bool mostrarBotaoVoltar;

  const AppbarWidget({
    super.key,
    required this.leadingName,
    this.mostrarBotaoVoltar = false,
  });

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 380;
    return AppBar(
      toolbarHeight: 80,
      leadingWidth: compacto
          ? (mostrarBotaoVoltar ? 126 : 100)
          : (mostrarBotaoVoltar ? 180 : 140),
      backgroundColor: Colors.white,
      leading: Center(
        child: mostrarBotaoVoltar
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFFEF9737),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Flexible(
                    child: Text(
                      leadingName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFEF9737),
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                leadingName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFEF9737),
                ),
              ),
      ),
      title: Image.asset(
        'assets/image/Parceiros.png',
        height: 70,
        width: 70,
        fit: BoxFit.contain,
      ),
      centerTitle: true,
      actions: [
        SizedBox(
          width: compacto ? 40 : 46,
          child: Consumer<NotificacaoController>(
            builder: (context, notificacao, _) {
              final count = notificacao.naoLidas;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      Icons.notifications_none,
                      color: Color(0xFFEF9737),
                    ),
                    onPressed: () async {
                      notificacao.marcarComoLidas();
                      final id = await showModalBottomSheet<String>(
                        context: context,
                        isScrollControlled: true,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                        builder: (_) => const NotificacoesSheet(),
                      );
                      if (!context.mounted || id == null) return;
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PetNotificacaoView(animalId: id)));
                    },
                  ),
                  if (count > 0)
                    Positioned(
                      right: 0,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          count > 9 ? '9+' : '$count',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SizedBox(width: compacto ? 62 : 76, child: const AvatarButton()),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(80.0);
}
