import 'package:flutter/widgets.dart';
import 'package:ringolingo/l10n/app_localizations.dart';
import 'package:ringolingo/services/idioma_service.dart';

export 'package:ringolingo/l10n/app_localizations.dart';

/// `context.t.chave` em qualquer tela.
extension TextosDoApp on BuildContext {
  AppLocalizations get t => AppLocalizations.of(this);
}

/// Para código sem BuildContext (serviços, notificações).
class Textos {
  Textos._();

  static AppLocalizations get atual =>
      lookupAppLocalizations(Locale(IdiomaService.app.value));
}

/// Textos que dependem de dados (nomes de Ringos, missões, conquistas e
/// idiomas). O servidor manda em português; aqui viram o idioma do app.
extension TextosDinamicos on AppLocalizations {
  String nomeRingo(String nome) => switch (nome) {
    'Garçom' => ringoGarcom,
    'Entrevistador' => ringoEntrevistador,
    _ => nome,
  };

  String nomeMissao(String nome) => switch (nome) {
    'Conversador' => missaoConversadorNome,
    'Tagarela' => missaoTagarelaNome,
    'Explorador' => missaoExploradorNome,
    'Maratonista' => missaoMaratonistaNome,
    'Investigador' => missaoInvestigadorNome,
    'Em cena' => missaoEmCenaNome,
    'Viajante' => missaoViajanteNome,
    _ => nome,
  };

  String descricaoMissao(String nome, String original) => switch (nome) {
    'Conversador' => missaoConversadorDesc,
    'Tagarela' => missaoTagarelaDesc,
    'Explorador' => missaoExploradorDesc,
    'Maratonista' => missaoMaratonistaDesc,
    'Investigador' => missaoInvestigadorDesc,
    'Em cena' => missaoEmCenaDesc,
    'Viajante' => missaoViajanteDesc,
    _ => original,
  };

  String nomeConquista(String nome) => switch (nome) {
    'Mensageiro' => conquistaMensageiroNome,
    'Acumulador' => conquistaAcumuladorNome,
    'Veterano' => conquistaVeteranoNome,
    'Evoluído' => conquistaEvoluidoNome,
    'Colecionador' => conquistaColecionadorNome,
    'Primeiros passos' => conquistaPrimeirosPassosNome,
    'Dedicado' => conquistaDedicadoNome,
    'Orador' => conquistaOradorNome,
    'Aprendiz' => conquistaAprendizNome,
    'Curioso' => conquistaCuriosoNome,
    'Ator' => conquistaAtorNome,
    'Poliglota' => conquistaPoliglotaNome,
    'Turma' => conquistaTurmaNome,
    'Disciplinado' => conquistaDisciplinadoNome,
    _ => nome,
  };

  String descricaoConquista(String nome, String original) => switch (nome) {
    'Mensageiro' => conquistaMensageiroDesc,
    'Acumulador' => conquistaAcumuladorDesc,
    'Veterano' => conquistaVeteranoDesc,
    'Evoluído' => conquistaEvoluidoDesc,
    'Colecionador' => conquistaColecionadorDesc,
    'Primeiros passos' => conquistaPrimeirosPassosDesc,
    'Dedicado' => conquistaDedicadoDesc,
    'Orador' => conquistaOradorDesc,
    'Aprendiz' => conquistaAprendizDesc,
    'Curioso' => conquistaCuriosoDesc,
    'Ator' => conquistaAtorDesc,
    'Poliglota' => conquistaPoliglotaDesc,
    'Turma' => conquistaTurmaDesc,
    'Disciplinado' => conquistaDisciplinadoDesc,
    _ => original,
  };

  /// Passo [n] (a partir de 1) da cena.
  String passoCena(String id, int n) => switch ('$id.$n') {
    'pedir_cafe.1' => cena_pedir_cafe_p1,
    'pedir_cafe.2' => cena_pedir_cafe_p2,
    'pedir_cafe.3' => cena_pedir_cafe_p3,
    'reservar_mesa.1' => cena_reservar_mesa_p1,
    'reservar_mesa.2' => cena_reservar_mesa_p2,
    'reservar_mesa.3' => cena_reservar_mesa_p3,
    'reservar_mesa.4' => cena_reservar_mesa_p4,
    'apresentar_se.1' => cena_apresentar_se_p1,
    'apresentar_se.2' => cena_apresentar_se_p2,
    'apresentar_se.3' => cena_apresentar_se_p3,
    'perguntar_empresa.1' => cena_perguntar_empresa_p1,
    'perguntar_empresa.2' => cena_perguntar_empresa_p2,
    'perguntar_empresa.3' => cena_perguntar_empresa_p3,
    'planejar_fds.1' => cena_planejar_fds_p1,
    'planejar_fds.2' => cena_planejar_fds_p2,
    'planejar_fds.3' => cena_planejar_fds_p3,
    'recomendar_filme.1' => cena_recomendar_filme_p1,
    'recomendar_filme.2' => cena_recomendar_filme_p2,
    'recomendar_filme.3' => cena_recomendar_filme_p3,
    'planejar_passeio.1' => cena_planejar_passeio_p1,
    'planejar_passeio.2' => cena_planejar_passeio_p2,
    'planejar_passeio.3' => cena_planejar_passeio_p3,
    'contar_dia.1' => cena_contar_dia_p1,
    'contar_dia.2' => cena_contar_dia_p2,
    'contar_dia.3' => cena_contar_dia_p3,
    _ => '',
  };

  /// Dica do passo [n] da cena: o que tentar, sem a frase pronta.
  String dicaPassoCena(String id, int n) => switch ('$id.$n') {
    'pedir_cafe.1' => cena_pedir_cafe_d1,
    'pedir_cafe.2' => cena_pedir_cafe_d2,
    'pedir_cafe.3' => cena_pedir_cafe_d3,
    'reservar_mesa.1' => cena_reservar_mesa_d1,
    'reservar_mesa.2' => cena_reservar_mesa_d2,
    'reservar_mesa.3' => cena_reservar_mesa_d3,
    'reservar_mesa.4' => cena_reservar_mesa_d4,
    'apresentar_se.1' => cena_apresentar_se_d1,
    'apresentar_se.2' => cena_apresentar_se_d2,
    'apresentar_se.3' => cena_apresentar_se_d3,
    'perguntar_empresa.1' => cena_perguntar_empresa_d1,
    'perguntar_empresa.2' => cena_perguntar_empresa_d2,
    'perguntar_empresa.3' => cena_perguntar_empresa_d3,
    'planejar_fds.1' => cena_planejar_fds_d1,
    'planejar_fds.2' => cena_planejar_fds_d2,
    'planejar_fds.3' => cena_planejar_fds_d3,
    'recomendar_filme.1' => cena_recomendar_filme_d1,
    'recomendar_filme.2' => cena_recomendar_filme_d2,
    'recomendar_filme.3' => cena_recomendar_filme_d3,
    'planejar_passeio.1' => cena_planejar_passeio_d1,
    'planejar_passeio.2' => cena_planejar_passeio_d2,
    'planejar_passeio.3' => cena_planejar_passeio_d3,
    'contar_dia.1' => cena_contar_dia_d1,
    'contar_dia.2' => cena_contar_dia_d2,
    'contar_dia.3' => cena_contar_dia_d3,
    _ => '',
  };

  String dificuldade(String d) =>
      d == 'medio' ? dificuldadeMedio : dificuldadeFacil;

  String tituloCena(String id) => switch (id) {
    'pedir_cafe' => cena_pedir_cafe_titulo,
    'reservar_mesa' => cena_reservar_mesa_titulo,
    'apresentar_se' => cena_apresentar_se_titulo,
    'perguntar_empresa' => cena_perguntar_empresa_titulo,
    'planejar_fds' => cena_planejar_fds_titulo,
    'recomendar_filme' => cena_recomendar_filme_titulo,
    'planejar_passeio' => cena_planejar_passeio_titulo,
    'contar_dia' => cena_contar_dia_titulo,
    _ => id,
  };

  /// Categoria de erro (resumo semanal).
  String tipoDeErro(String tipo) => switch (tipo) {
    'tense' => erroTipoTense,
    'article' => erroTipoArticle,
    'preposition' => erroTipoPreposition,
    'agreement' => erroTipoAgreement,
    'word_order' => erroTipoWordOrder,
    'vocabulary' => erroTipoVocabulary,
    'spelling' => erroTipoSpelling,
    _ => erroTipoOther,
  };

  /// Nome do idioma para listas ("Inglês").
  String nomeIdioma(String codigo) => switch (codigo) {
    'pt' => nomeIdiomaPt,
    'es' => nomeIdiomaEs,
    'fr' => nomeIdiomaFr,
    _ => nomeIdiomaEn,
  };

  /// Nome do idioma no meio de uma frase ("inglês").
  String idiomaNaFrase(String codigo) => switch (codigo) {
    'es' => idiomaEsFrase,
    'fr' => idiomaFrFrase,
    _ => idiomaEnFrase,
  };

  /// Idioma que a pessoa está praticando, no meio de uma frase.
  String get idiomaPraticado => idiomaNaFrase(IdiomaService.aprendizado);
}
