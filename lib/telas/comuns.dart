import 'package:material_ui/material_ui.dart';

import '../estoque.dart';
import '../modelo.dart';
import '../tema.dart';

class BotaoTema extends StatelessWidget {
  const BotaoTema(this.tema, {super.key});
  final ControleTema tema;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: tema,
    builder: (_, _, _) => IconButton(
      tooltip: tema.escuro ? 'Mudar para tema claro' : 'Mudar para tema escuro',
      icon: Icon(
        tema.escuro ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      ),
      onPressed: tema.alternar,
    ),
  );
}

IconData iconeCategoria(String c) => switch (c) {
  'Módulos' => Icons.developer_board,
  'Sensores' => Icons.sensors,
  'Ferramentas' => Icons.build_outlined,
  'Equipamentos' => Icons.speed,
  'Reagentes' => Icons.science_outlined,
  _ => Icons.memory,
};

class FotoItem extends StatelessWidget {
  const FotoItem({
    super.key,
    required this.estoque,
    required this.item,
    this.largura,
    required this.altura,
  });
  final Estoque estoque;
  final Item item;
  final double? largura;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final arquivo = estoque.arquivoFoto(item);
    final icone = Center(
      child: Icon(
        iconeCategoria(item.categoria),
        size: altura * .5,
        color: cores.onSurfaceVariant,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: largura,
        height: altura,
        color: cores.surfaceContainer,
        child: arquivo == null
            ? icone
            : Image.file(
                arquivo,
                fit: BoxFit.cover,
                cacheHeight:
                    (altura * 2 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                errorBuilder: (_, _, _) => icone,
              ),
      ),
    );
  }
}

void avisar(BuildContext context, String texto) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String acao,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(acao),
          ),
        ],
      ),
    ) ??
    false;

/// Cria ou edita um local. Devolve o nome salvo, ou nulo se foi cancelado.
Future<String?> editarLocal(
  BuildContext context,
  Estoque estoque, [
  Local? local,
]) => showDialog<String>(
  context: context,
  builder: (_) => _DialogoLocal(estoque: estoque, local: local),
);

class _DialogoLocal extends StatefulWidget {
  const _DialogoLocal({required this.estoque, this.local});
  final Estoque estoque;
  final Local? local;

  @override
  State<_DialogoLocal> createState() => _DialogoLocalState();
}

class _DialogoLocalState extends State<_DialogoLocal> {
  late final _nome = TextEditingController(text: widget.local?.nome);
  late final _grupo = TextEditingController(text: widget.local?.grupo);
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _grupo.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome');
      return;
    }
    final ok = await widget.estoque.salvarLocal(
      Local(id: widget.local?.id, nome: nome, grupo: _grupo.text.trim()),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, nome);
    } else {
      setState(() => _erro = 'Já existe um local com este nome');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.local == null ? 'Novo local' : 'Editar local'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nome,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nome',
            hintText: 'Gaveta A3',
            errorText: _erro,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _grupo,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Grupo (opcional)',
            hintText: 'Gaveteiro',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(onPressed: _salvar, child: const Text('Salvar')),
    ],
  );
}
