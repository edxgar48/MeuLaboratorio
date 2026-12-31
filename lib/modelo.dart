import 'package:intl/intl.dart';

const categorias = [
  'Componentes',
  'Módulos',
  'Sensores',
  'Ferramentas',
  'Equipamentos',
  'Reagentes',
];
const categoriaReagentes = 'Reagentes';
const unidades = ['un', 'fr', 'm', 'g', 'kg', 'ml', 'L'];

class Local {
  const Local({this.id, required this.nome, this.grupo = ''});
  final int? id;
  final String nome;
  final String grupo;

  factory Local.deMapa(Map<String, Object?> m) => Local(
    id: m['id'] as int?,
    nome: m['nome'] as String,
    grupo: m['grupo'] as String? ?? '',
  );
  Map<String, Object?> paraMapa() => {'id': id, 'nome': nome, 'grupo': grupo};
}

class Item {
  const Item({
    this.id,
    required this.nome,
    required this.categoria,
    this.descricao = '',
    this.quantidade = 0,
    this.unidade = 'un',
    this.localId,
    this.valorCentavos = 0,
    this.minimo = 0,
    this.foto,
    this.validade,
    this.risco = '',
  });

  final int? id;
  final String nome;
  final String categoria;
  final String descricao;
  final double quantidade;
  final String unidade;
  final int? localId;
  final int valorCentavos;
  final double minimo;

  /// Nome do arquivo dentro da pasta de fotos, nunca um caminho.
  final String? foto;
  final DateTime? validade;
  final String risco;

  bool get estoqueBaixo => quantidade < minimo;
  int get totalCentavos => (quantidade * valorCentavos).round();

  bool vencido(DateTime agora) =>
      validade != null &&
      validade!.isBefore(DateTime(agora.year, agora.month, agora.day));

  factory Item.deMapa(Map<String, Object?> m) => Item(
    id: m['id'] as int?,
    nome: m['nome'] as String,
    categoria: m['categoria'] as String,
    descricao: m['descricao'] as String? ?? '',
    quantidade: (m['quantidade'] as num).toDouble(),
    unidade: m['unidade'] as String? ?? 'un',
    localId: m['local_id'] as int?,
    valorCentavos: m['valor_centavos'] as int? ?? 0,
    minimo: (m['minimo'] as num? ?? 0).toDouble(),
    foto: m['foto'] as String?,
    validade: m['validade'] == null
        ? null
        : DateTime.parse(m['validade'] as String),
    risco: m['risco'] as String? ?? '',
  );

  Map<String, Object?> paraMapa() => {
    'id': id,
    'nome': nome,
    'categoria': categoria,
    'descricao': descricao,
    'quantidade': quantidade,
    'unidade': unidade,
    'local_id': localId,
    'valor_centavos': valorCentavos,
    'minimo': minimo,
    'foto': foto,
    'validade': validade?.toIso8601String().substring(0, 10),
    'risco': risco,
  };
}

class Movimentacao {
  const Movimentacao({
    required this.itemId,
    required this.variacao,
    required this.motivo,
    required this.data,
  });
  final int itemId;
  final double variacao;
  final String motivo;
  final DateTime data;

  factory Movimentacao.deMapa(Map<String, Object?> m) => Movimentacao(
    itemId: m['item_id'] as int,
    variacao: (m['variacao'] as num).toDouble(),
    motivo: m['motivo'] as String? ?? '',
    data: DateTime.parse(m['data'] as String),
  );
}

final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final _numero = NumberFormat('#,##0.###', 'pt_BR');

String formatarCentavos(int c) => _moeda.format(c / 100);
String formatarNumero(double n) => _numero.format(n);
String formatarData(DateTime d) => DateFormat('dd/MM/yyyy').format(d);

/// Lê números digitados no padrão brasileiro ("1.234,50") ou com ponto
/// decimal ("4.50"). Devolve nulo quando o texto não é um número válido.
double? lerNumero(String texto) {
  var t = texto.replaceAll(RegExp(r'[R$\s]'), '');
  if (t.isEmpty) return 0;
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  if (!RegExp(r'^\d+(\.\d*)?$|^\.\d+$').hasMatch(t)) return null;
  return double.tryParse(t);
}

/// Texto em minúsculas e sem acentos, para a busca.
String normalizar(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : para[i]);
  }
  return b.toString();
}
