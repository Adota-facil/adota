import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:adota_facil/view/pages/dashboard_view.dart';
import 'package:adota_facil/view/pages/admin_registros_view.dart';
import 'package:adota_facil/services/push_service.dart';
import 'package:adota_facil/services/chat_push_service.dart';
import 'package:provider/provider.dart';

class ConfigView extends StatefulWidget {
  const ConfigView({super.key});

  @override
  State<ConfigView> createState() => _ConfigViewState();
}

class _ConfigViewState extends State<ConfigView> {
  final _push = PushService();
  bool _pushAtivo = false;
  bool _pushCarregando = true;

  @override
  void initState() {
    super.initState();
    _push.ativo().then((ativo) {
      if (mounted) setState(() { _pushAtivo = ativo; _pushCarregando = false; });
    }).catchError((Object _) {
      if (mounted) setState(() => _pushCarregando = false);
    });
  }

  Future<void> _alternarPush(bool valor) async {
    if (_pushCarregando) return;
    setState(() => _pushCarregando = true);
    try {
      await _push.configurar(valor);
      if (mounted) setState(() => _pushAtivo = valor);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is StateError ? e.message.toString() : 'Não foi possível configurar notificações.')));
    } finally { if (mounted) setState(() => _pushCarregando = false); }
  }

  Widget _construirSecao({required String titulo, required List<Widget> itens}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFFAFAFA),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE0E0E0), width: 1.2),
          ),
          child: Column(children: itens),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _construirOpcaoClique({
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
    Color corIcone = Colors.blue,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            Icon(icone, color: corIcone, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitulo,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.black26),
          ],
        ),
      ),
    );
  }

  Widget construirOpcaoAlternar({
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required bool valorAtual,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          Icon(icone, color: Colors.blue, size: 22),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitulo,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Switch(
            value: valorAtual,
            onChanged: onChanged,
            activeThumbColor: Colors.blue,
          ),
        ],
      ),
    );
  }

  Future<void> _alterarSenha(BuildContext context) async {
    final senhaAtualController = TextEditingController();
    final novaSenhaController = TextEditingController();
    final confirmarSenhaController = TextEditingController();

    final dados = await showDialog<(String, String)?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Alterar senha'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: senhaAtualController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Senha atual',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: novaSenhaController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nova senha',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmarSenhaController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmar nova senha',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final senhaAtual = senhaAtualController.text;
              final novaSenha = novaSenhaController.text;

              if (senhaAtual.isEmpty || novaSenha.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('A nova senha deve ter pelo menos 6 caracteres.'),
                  ),
                );
                return;
              }
              if (novaSenha != confirmarSenhaController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('As senhas não coincidem.')),
                );
                return;
              }

              Navigator.of(dialogContext).pop((senhaAtual, novaSenha));
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    senhaAtualController.dispose();
    novaSenhaController.dispose();
    confirmarSenhaController.dispose();

    if (dados == null || !context.mounted) return;

    final authController = context.read<AuthController>();
    final sucesso = await authController.alterarSenha(
      senhaAtual: dados.$1,
      novaSenha: dados.$2,
    );
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sucesso
              ? 'Senha alterada com sucesso.'
              : (authController.erro ?? 'Não foi possível alterar a senha.'),
        ),
      ),
    );
  }

  Future<void> _confirmarSaida(BuildContext context) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sair da conta'),
        content: const Text('Tem certeza que deseja encerrar a sessão?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sair', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmou != true || !context.mounted) return;

    await context.read<AuthController>().logout();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sessão encerrada com sucesso.')),
    );
  }

  Future<void> _confirmarExclusao(BuildContext context) async {
    final senhaController = TextEditingController();
    final contaComSenha = FirebaseAuth.instance.currentUser?.providerData.any((p) => p.providerId == 'password') ?? true;
    final senha = !contaComSenha ? '' : await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir conta'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Essa ação é permanente e não pode ser desfeita. Informe sua '
              'senha para continuar.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: senhaController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Senha atual',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              if (senhaController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe sua senha.')),
                );
                return;
              }
              Navigator.of(dialogContext).pop(senhaController.text);
            },
            child: const Text('Excluir', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    senhaController.dispose();

    if (senha == null || !context.mounted) return;

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar exclusão'),
        content: const Text(
          'Tem certeza que deseja excluir permanentemente sua conta e seus '
          'dados?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sim, excluir', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmou != true || !context.mounted) return;

    final authController = context.read<AuthController>();
    final sucesso = await authController.excluirConta(senha: senha);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sucesso
              ? 'Conta excluída. A limpeza dos dados será processada pelo servidor.'
              : (authController.erro ?? 'Não foi possível excluir a conta.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authController = context.watch<AuthController>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Configurações',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Gerencie as preferências e segurança do seu aplicativo:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            if (_push.disponivel)
              _construirSecao(titulo: 'Notificações', itens: [
                SwitchListTile(
                  title: const Text('Novos animais'),
                  subtitle: const Text('Receber avisos push de novos anúncios'),
                  value: _pushAtivo,
                  onChanged: _pushCarregando ? null : _alternarPush,
                ),
                if (authController.usuarioId != null)
                  _ChatPushOpcao(key: ValueKey(authController.usuarioId), uid: authController.usuarioId!),
              ]),
            if (authController.logado)
              _construirSecao(
              titulo: 'Segurança',
              itens: [
                _construirOpcaoClique(
                  icone: Icons.lock_outline,
                  titulo: 'Alterar Senha',
                  subtitulo: 'Atualize sua credencial de acesso',
                  onTap: () => _alterarSenha(context),
                ),
              ],
            ),
            if (authController.logado)
              FutureBuilder<IdTokenResult?>(
                future: FirebaseAuth.instance.currentUser?.getIdTokenResult(),
                builder: (context, snapshot) {
                  if (snapshot.data?.claims?['admin'] != true) return const SizedBox.shrink();
                  return _construirSecao(titulo: 'Administração', itens: [
                    _construirOpcaoClique(
                      icone: Icons.dashboard_outlined,
                      titulo: 'Dashboard',
                      subtitulo: 'Indicadores da plataforma',
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DashboardView())),
                    ),
                    for (final item in {'usuarios':'Usuários', 'animais':'Animais e moderação', 'denuncias':'Denúncias', 'auditoria':'Auditoria'}.entries)
                      _construirOpcaoClique(icone: Icons.admin_panel_settings_outlined, titulo: item.value, subtitulo: 'Gestão administrativa', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdminRegistrosView(colecao: item.key, titulo: item.value)))),
                  ]);
                },
              ),
            if (authController.logado)
              _construirSecao(
                titulo: 'Conta',
                itens: [
                  _construirOpcaoClique(
                    icone: Icons.logout,
                    titulo: 'Sair da Conta',
                    subtitulo: 'Encerrar a sessão neste dispositivo',
                    corIcone: Colors.red,
                    onTap: () => _confirmarSaida(context),
                  ),
                ],
              ),
            if (authController.logado)
              _construirSecao(
                titulo: 'Zona de Perigo',
                itens: [
                  _construirOpcaoClique(
                    icone: Icons.delete_forever_outlined,
                    titulo: 'Excluir Conta',
                    subtitulo:
                        'Apagar permanentemente seus dados do aplicativo',
                    corIcone: Colors.red,
                    onTap: () => _confirmarExclusao(context),
                  ),
                ],
              ),
            Center(
              child: Text(
                'Adota Fácil v1.0.3',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatPushOpcao extends StatefulWidget {
  final String uid;
  const _ChatPushOpcao({super.key, required this.uid});

  @override
  State<_ChatPushOpcao> createState() => _ChatPushOpcaoState();
}

class _ChatPushOpcaoState extends State<_ChatPushOpcao> {
  bool _ativo = false, _ocupado = true;

  @override
  void initState() {
    super.initState();
    ChatPushService.instance.ativo(widget.uid).then((ativo) {
      if (mounted) setState(() { _ativo = ativo; _ocupado = false; });
    }).catchError((Object _) {
      if (mounted) setState(() => _ocupado = false);
    });
  }

  Future<void> _alternar(bool valor) async {
    setState(() => _ocupado = true);
    try {
      await ChatPushService.instance.configurar(widget.uid, valor);
      if (mounted) setState(() => _ativo = valor);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is StateError ? e.message.toString() : 'Não foi possível configurar o push do chat.'),
      ));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: const Text('Novas mensagens'),
    subtitle: const Text('Receber notificações do chat mesmo com o app fechado'),
    value: _ativo,
    onChanged: _ocupado ? null : _alternar,
  );
}
