import 'package:flutter/material.dart';

class CuriosidadesView extends StatelessWidget {
  const CuriosidadesView({super.key});

  @override
  Widget build(BuildContext context) {
    const dicas = {
      'Adoção responsável': 'Considere o tempo, o espaço e os recursos necessários para cuidar do animal durante toda a vida.',
      'Saúde e vacinação': 'Procure um médico veterinário para definir o calendário de vacinação e os cuidados adequados.',
      'Castração': 'Converse com o veterinário sobre o momento adequado e os cuidados após a cirurgia.',
      'Adaptação ao lar': 'Prepare um ambiente seguro, ofereça água, alimento adequado e respeite o tempo de adaptação.',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Adoção responsável')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: dicas.entries.map((item) => Card(
          child: ListTile(
            leading: const Icon(Icons.pets, color: Color(0xFF4998E5)),
            title: Text(item.key),
            subtitle: Text(item.value),
          ),
        )).toList(),
      ),
    );
  }
}
