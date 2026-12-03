import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';
import 'package:adota_facil/models/repositories/pesquisa_animal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

PetModel pet(String id,String nome,{bool adotado=false}) => PetModel(id:id,nome:nome,especie:'Cachorro',statusSaude:'Vacinado',idade:'2 anos',porte:'Médio',genero:'Macho',localizacao:'São João, Pernambuco',adotado:adotado);
class FakePaginas implements AnimalPaginadoRepository {
  int chamadas = 0;
  @override
  Future<PaginaAnimais> buscarPagina({String? categoria,Object? cursor}) async {
    chamadas++;
    final i = (cursor as int?) ?? 0;
    return PaginaAnimais([pet('$i',i == 5 ? 'José' : 'Boby')],i+1,i<5);
  }
}
void main(){
  test('busca sem acento e ignora animais adotados',(){
    const filtro=FiltroPesquisaAnimal(termo:'jose',regiao:'sao joao');
    expect(filtro.corresponde(pet('1','José')),true);
    expect(filtro.corresponde(pet('2','José',adotado:true)),false);
  });
  test('continua busca em paginas sem baixar todo o catalogo',() async {
    final fake=FakePaginas();
    final repo=PesquisaAnimalRepository(repository:fake);
    const filtro=FiltroPesquisaAnimal(termo:'jose');
    final primeira=await repo.pesquisar(filtro);
    expect(primeira.animais,isEmpty);
    expect(primeira.temMais,true);
    expect(fake.chamadas,4);
    final segunda=await repo.pesquisar(filtro,cursor:primeira.cursor);
    expect(segunda.animais.single.nome,'José');
    expect(segunda.temMais,false);
    expect(fake.chamadas,6);
  });
}
