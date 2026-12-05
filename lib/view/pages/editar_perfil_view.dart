import 'package:adota_facil/models/usuario_model.dart';
import 'package:adota_facil/services/celular_brasileiro.dart';
import 'package:adota_facil/models/repositories/edicao_perfil_repository.dart';
import 'package:flutter/material.dart';

class EditarPerfilView extends StatefulWidget {
  final UsuarioModel usuario;
  final EdicaoPerfilRepository? repositorio;
  const EditarPerfilView({super.key, required this.usuario, this.repositorio});
  @override
  State<EditarPerfilView> createState() => _EditarPerfilViewState();
}

class _EditarPerfilViewState extends State<EditarPerfilView> {
  final _form = GlobalKey<FormState>();
  late final EdicaoPerfilRepository _repository;
  late final TextEditingController _nome, _telefone, _estado, _cidade, _email;
  late String _tipo;
  late String _tipoAnunciante;
  static const _tiposAnunciante = ['Protetor Independente', 'ONG', 'Abrigo'];
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repositorio ?? EdicaoPerfilRepository();
    final u = widget.usuario;
    _nome = TextEditingController(text: u.nome);
    final telefone = u.telefone ?? '';
    _telefone = TextEditingController(text: CelularBrasileiro.valido(telefone)
        ? CelularBrasileiro.formatar(telefone) : telefone);
    _estado = TextEditingController(text: u.estado);
    _cidade = TextEditingController(text: u.cidade);
    _email = TextEditingController(text: u.email);
    _tipo = ['adotante', 'anunciante', 'ambos'].contains(u.tipo) ? u.tipo : 'adotante';
    _tipoAnunciante = _tiposAnunciante.contains(u.tipoAnunciante) ? u.tipoAnunciante! : _tiposAnunciante.first;
  }

  @override
  void dispose() {
    for (final c in [_nome, _telefone, _estado, _cidade, _email]) { c.dispose(); }
    super.dispose();
  }

  void _mensagem(String texto) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _salvar() async {
    if (_salvando || !_form.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await _repository.salvar(uid: widget.usuario.id, nome: _nome.text, telefone: CelularBrasileiro.valido(_telefone.text)
            ? CelularBrasileiro.normalizar(_telefone.text) : _telefone.text,
        estado: _estado.text, cidade: _cidade.text, tipo: _tipo, tipoAnunciante: _tipoAnunciante);
      if (!mounted) return;
      _mensagem('Perfil atualizado.');
      Navigator.pop(context);
    } catch (_) {
      _mensagem('Não foi possível atualizar o perfil.');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _alterarEmail() async {
    if (_salvando) return;
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      _mensagem('Informe um e-mail válido.');
      return;
    }
    if (email == widget.usuario.email) {
      _mensagem('Informe um e-mail diferente do atual.');
      return;
    }
    final senha = await showDialog<String>(context: context, builder: (_) => const _ConfirmarSenha());
    if (!mounted || senha == null) return;
    setState(() => _salvando = true);
    try {
      await _repository.solicitarEmail(email, senha);
      _mensagem('Confirme o link enviado ao novo e-mail e depois toque em Sincronizar e-mail.');
    } catch (_) {
      _mensagem('Não foi possível solicitar a alteração. Confira o e-mail, a senha e o método de login.');
    } finally { if (mounted) setState(() => _salvando = false); }
  }

  Future<void> _sincronizar() async {
    setState(() => _salvando = true);
    try {
      final email = await _repository.sincronizarEmail(widget.usuario.id);
      if (mounted && email != null) _email.text = email;
      _mensagem(email == null ? 'Confirme o e-mail antes de sincronizar.' : 'E-mail sincronizado.');
    } catch (_) { _mensagem('Entre novamente na conta e tente sincronizar.'); }
    finally { if (mounted) setState(() => _salvando = false); }
  }

  Widget _campo(String titulo, TextEditingController c, {bool obrigatorio = false, TextInputType? teclado}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(controller: c, enabled: !_salvando, keyboardType: teclado,
      decoration: InputDecoration(labelText: titulo, border: const OutlineInputBorder()),
      validator: (v) => obrigatorio && (v ?? '').trim().isEmpty ? 'Preencha este campo.' : null),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Editar perfil')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      _campo('Nome completo', _nome, obrigatorio: true),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _telefone,
          enabled: !_salvando,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: const [MascaraCelularBrasileiro()],
          decoration: const InputDecoration(
            labelText: 'WhatsApp',
            hintText: '(xx) xxxxx-xxxx',
            border: OutlineInputBorder(),
          ),
          validator: (valor) => valor == (widget.usuario.telefone ?? '')
              ? null : CelularBrasileiro.validar(valor, obrigatorio: false),
        ),
      ),
      _campo('Estado (UF)', _estado),
      _campo('Cidade', _cidade),
      DropdownButtonFormField<String>(
        initialValue: _tipo,
        decoration: const InputDecoration(labelText: 'Tipo de usuário'),
        items: const [
          DropdownMenuItem(value: 'adotante', child: Text('Adotante')),
          DropdownMenuItem(value: 'anunciante', child: Text('Anunciante')),
          DropdownMenuItem(value: 'ambos', child: Text('Adotante e anunciante')),
        ],
        onChanged: _salvando ? null : (v) => setState(() => _tipo = v!),
      ),
      if (_tipo != 'adotante')
        DropdownButtonFormField<String>(
          initialValue: _tipoAnunciante,
          decoration: const InputDecoration(labelText: 'Tipo de anunciante'),
          items: _tiposAnunciante.map((tipo) => DropdownMenuItem(value: tipo, child: Text(tipo))).toList(),
          onChanged: _salvando ? null : (v) => setState(() => _tipoAnunciante = v!),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _salvando ? null : _salvar, child: const Text('Salvar alterações')),
      const Divider(height: 40),
      _campo('E-mail', _email, teclado: TextInputType.emailAddress),
      OutlinedButton(onPressed: _salvando ? null : _alterarEmail, child: const Text('Solicitar alteração de e-mail')),
      TextButton(onPressed: _salvando ? null : _sincronizar, child: const Text('Sincronizar e-mail confirmado')),
      if (_salvando) const Center(child: CircularProgressIndicator()),
    ])),
  );
}

class _ConfirmarSenha extends StatefulWidget {
  const _ConfirmarSenha();
  @override
  State<_ConfirmarSenha> createState() => _ConfirmarSenhaState();
}
class _ConfirmarSenhaState extends State<_ConfirmarSenha> {
  final _senha = TextEditingController();
  @override
  void dispose() { _senha.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Confirme sua senha'),
    content: TextField(controller: _senha, obscureText: true, decoration: const InputDecoration(labelText: 'Senha atual')),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: () { if (_senha.text.isNotEmpty) Navigator.pop(context, _senha.text); }, child: const Text('Confirmar')),
    ],
  );
}
