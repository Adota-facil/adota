import 'package:adota_facil/models/pet_model.dart';
import 'package:adota_facil/services/cache_catalogo.dart';
import 'package:adota_facil/models/repositories/animal_api_repository.dart';
import 'package:adota_facil/models/repositories/animal_repository.dart';

String normalizarPesquisa(String valor) {
  const orig = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const dest = 'aaaaaeeeeiiiiooooouuuuc';
  var texto = valor.toLowerCase().trim();
  for (var i = 0; i < orig.length; i++) {
    texto = texto.replaceAll(orig[i], dest[i]);
  }
  return texto;
}

class FiltroPesquisaAnimal {
  final String termo, categoria, raca, idade, regiao;
  const FiltroPesquisaAnimal({this.termo = '', this.categoria = '', this.raca = '', this.idade = '', this.regiao = ''});

  bool corresponde(PetModel pet) {
    bool contem(String valor, String filtro) => normalizarPesquisa(valor).contains(normalizarPesquisa(filtro));
    final texto = [pet.nome, pet.especie, pet.raca, pet.idade, pet.porte, pet.localizacao, pet.statusSaude].join(' ');
    return !pet.adotado &&
      contem(texto, termo) && contem(pet.raca, raca) && contem(pet.idade, idade) &&
      contem(pet.localizacao, regiao) &&
      (categoria.isEmpty || normalizarPesquisa(pet.especie) == normalizarPesquisa(categoria));
  }
}

class PesquisaAnimalRepository {
  final AnimalPaginadoRepository _repository;
  final CacheCatalogo? cache;
  PesquisaAnimalRepository({AnimalPaginadoRepository? repository, CacheCatalogo? cache})
      : _repository = repository ?? repositorioPaginadoDeAnimais(),
        cache = cache ?? (repository == null ? CacheCatalogo.padrao() : null);

  Future<PaginaAnimais> pesquisar(FiltroPesquisaAnimal filtro, {Object? cursor}) async {
    final resultados = <PetModel>[];
    var proximo = cursor;
    var temMais = true;
    // Limita a leitura por ação; nunca baixa o catálogo inteiro de uma vez.
    for (var lote = 0; lote < 4 && resultados.length < 25 && temMais; lote++) {
      final pagina = await _repository.buscarPagina(
        categoria: filtro.categoria.isEmpty ? null : filtro.categoria,
        cursor: proximo,
      );
      if (lote == 0 && cursor == null) {
        await cache?.salvar(filtro.categoria.isEmpty ? 'Todos' : filtro.categoria, pagina.animais);
      }
      resultados.addAll(pagina.animais.where(filtro.corresponde));
      proximo = pagina.cursor;
      temMais = pagina.temMais;
    }
    return PaginaAnimais(resultados, proximo, temMais);
  }
}
