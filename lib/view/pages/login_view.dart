import 'package:adota_facil/controllers/auth_controller.dart';
import 'package:adota_facil/view/pages/cadastro_usuario_view.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  bool _senhaVisivel = false;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_formKey.currentState!.validate()) return;

    final authController = context.read<AuthController>();
    final sucesso = await authController.login(
      email: _emailController.text.trim(),
      senha: _senhaController.text,
    );

    if (!mounted) return;
    if (sucesso) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authController.erro ?? 'Erro ao entrar.')),
      );
    }
  }

  Future<void> _recuperarSenha() async {
    final auth = context.read<AuthController>();
    if (auth.carregando) return;
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _RecuperarSenhaDialog(emailInicial: _emailController.text),
    );
    if (!mounted || email == null) return;
    final sucesso = await auth.recuperarSenha(email: email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(sucesso
            ? 'Se houver uma conta vinculada a esse e-mail, você receberá um link para redefinir a senha. Confira também o spam.'
            : auth.erro ?? 'Não foi possível recuperar a senha.'),
      ),
    );
  }

  Future<void> _entrarComGoogle() async {
    final authController = context.read<AuthController>();
    final sucesso = await authController.loginComGoogle();

    if (!mounted) return;
    if (sucesso) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authController.erro ?? 'Erro ao entrar com Google.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authController = context.watch<AuthController>();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFEF9737)),
        title: const Text(
          'Entrar',
          style: TextStyle(
            color: Color(0xFFEF9737),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  border: OutlineInputBorder(),
                ),
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'Informe seu e-mail.';
                  }
                  if (!valor.contains('@')) return 'E-mail inválido.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _senhaController,
                obscureText: !_senhaVisivel,
                decoration: InputDecoration(
                  labelText: 'Senha',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _senhaVisivel ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _senhaVisivel = !_senhaVisivel),
                  ),
                ),
                validator: (valor) {
                  if (valor == null || valor.isEmpty) {
                    return 'Informe sua senha.';
                  }
                  return null;
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: authController.carregando ? null : _recuperarSenha,
                  child: const Text('Esqueci minha senha'),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: authController.carregando ? null : _entrar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEF9737),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: authController.carregando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Entrar',
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: authController.carregando ? null : _entrarComGoogle,
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Continuar com Google'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Color(0xFF4285F4)),
                  foregroundColor: const Color(0xFF4285F4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CadastroUsuarioView(),
                    ),
                  );
                },
                child: const Text('Não tem conta? Cadastre-se'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecuperarSenhaDialog extends StatefulWidget {
  final String emailInicial;
  const _RecuperarSenhaDialog({required this.emailInicial});

  @override
  State<_RecuperarSenhaDialog> createState() => _RecuperarSenhaDialogState();
}

class _RecuperarSenhaDialogState extends State<_RecuperarSenhaDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.emailInicial.trim());
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _enviar() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop(_email.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Recuperar senha'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Informe o e-mail da sua conta para receber um link de recuperação.'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'E-mail', border: OutlineInputBorder()),
            validator: (valor) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                    .hasMatch((valor ?? '').trim())
                ? null
                : 'Informe um e-mail válido.',
            onFieldSubmitted: (_) => _enviar(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
      FilledButton(onPressed: _enviar, child: const Text('Enviar link')),
    ],
  );
}
