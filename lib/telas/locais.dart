import 'package:material_ui/material_ui.dart';

import '../estoque.dart';
import '../modelo.dart';
import 'comuns.dart';

class AbaLocais extends StatelessWidget {
  const AbaLocais({super.key, required this.estoque, required this.abrir});
  final Estoque estoque;
  final void Function(Local) abrir;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    if (estoque.locais.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Cadastre gavetas, caixas e armários para saber onde cada item '
            'está.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: cores.onSurfaceVariant),
          ),
        ),
      );
    }
    final grupos = <String, List<Local>>{};
    for (final l in estoque.locais) {
      grupos.putIfAbsent(l.grupo, () => []).add(l);
    }
    final nomes = grupos.keys.toList()
      ..sort((a, b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : a.compareTo(b)));
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        for (final g in nomes) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              g.isEmpty ? 'Sem grupo' : g,
              style: TextStyle(
                color: cores.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          for (final l in grupos[g]!) _linha(context, l),
        ],
      ],
    );
  }

  Widget _linha(BuildContext context, Local l) {
    final aqui = estoque.itens.where((i) => i.localId == l.id).toList();
    return ListTile(
      title: Text(l.nome),
      subtitle: Text(
        aqui.isEmpty
            ? 'Vazio'
            : '${aqui.length == 1 ? '1 item' : '${aqui.length} itens'}: '
                  '${aqui.map((i) => i.nome).join(', ')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => abrir(l),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opções de ${l.nome}',
        onSelected: (acao) async {
          if (acao == 'editar') {
            await editarLocal(context, estoque, l);
          } else if (await confirmar(
            context,
            titulo: 'Excluir ${l.nome}?',
            texto: aqui.isEmpty
                ? 'Este local está vazio.'
                : 'Os itens guardados aqui continuam no estoque, sem local.',
            acao: 'Excluir',
          )) {
            await estoque.excluirLocal(l.id!);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'editar', child: Text('Editar')),
          PopupMenuItem(value: 'excluir', child: Text('Excluir')),
        ],
      ),
    );
  }
}
