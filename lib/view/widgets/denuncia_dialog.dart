import 'package:adota_facil/models/repositories/denuncia_repository.dart';
import 'package:flutter/material.dart';

class DenunciaDialog extends StatefulWidget {
  final String animalId;
  const DenunciaDialog({super.key, required this.animalId});
  @override
  State<DenunciaDialog> createState() => _DenunciaDialogState();
}

class _DenunciaDialogState extends State<DenunciaDialog> {
  final _motivo = TextEditingController();
  bool _enviando = false;
  String? _erro;

  @override
  void dispose() { _motivo.dispose(); super.dispose(); }

  Future<void> _enviar() async {
    if (_enviando) return;
    if (_motivo.text.trim().length < 5) {
      setState(() => _erro = 'Informe o motivo da denúncia.');
      return;
    }
    setState(() { _enviando = true; _erro = null; });
    try {
      await DenunciaRepository().enviar(widget.animalId, _motivo.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() { _enviando = false; _erro = 'Não foi possível enviar a denúncia.'; });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_enviando,
    child: AlertDialog(
      title: const Text('Denunciar anúncio'),
      content: TextField(controller: _motivo, maxLines: 4, maxLength: 500, enabled: !_enviando,
        decoration: InputDecoration(labelText: 'Motivo', errorText: _erro)),
      actions: [
        TextButton(onPressed: _enviando ? null : () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: _enviando ? null : _enviar, child: const Text('Enviar denúncia')),
      ],
    ),
  );
}
