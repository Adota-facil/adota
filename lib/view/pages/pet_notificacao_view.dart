import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/view/pages/perfil_pet_view.dart';
import 'package:flutter/material.dart';

String? idPetNotificacao(Map<String, dynamic> dados) {
  final valor = dados['animalId'];
  if (valor is! String || valor.isEmpty || valor.length > 150 ||
      valor == '.' || valor == '..' || valor.contains('/') ||
      valor.codeUnits.any((c) => c < 32 || c == 127)) return null;
  return valor;
}

class PetNotificacaoView extends StatefulWidget {
  final String animalId;
  final AnimalReader? repositorio;
  final Widget Function(PetModel)? construirPerfil;
  const PetNotificacaoView({super.key, required this.animalId, this.repositorio, this.construirPerfil});

  @override
  State<PetNotificacaoView> createState() => _PetNotificacaoViewState();
}

class _PetNotificacaoViewState extends State<PetNotificacaoView> {
  late Future<PetModel> _pet = _buscar();
  Future<PetModel> _buscar() async {
    final pet = await (widget.repositorio ?? repositorioDeAnimais()).buscarPorId(widget.animalId);
    if (pet.id != widget.animalId || pet.adotado) throw StateError('Anúncio indisponível.');
    return pet;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PetModel>(
    future: _pet,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done && snapshot.hasData) {
        return widget.construirPerfil?.call(snapshot.data!) ?? PerfilPetView(pet: snapshot.data!);
      }
      return Scaffold(appBar: AppBar(title: const Text('Pet da notificação')),
        body: Center(child: Padding(padding: const EdgeInsets.all(24), child:
          snapshot.connectionState != ConnectionState.done
            ? const Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(), SizedBox(height: 16), Text('Carregando anúncio…'),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('O anúncio pode não estar mais disponível ou houve uma falha na conexão.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => setState(() => _pet = _buscar()), child: const Text('Tentar novamente')),
              ]),
        )),
      );
    },
  );
}
