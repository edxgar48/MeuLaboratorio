import 'package:material_ui/material_ui.dart';

import '../estoque.dart';
import '../modelo.dart';
import '../tema.dart';
import 'comuns.dart';
import 'formulario.dart';

class TelaItem extends StatelessWidget {
  const TelaItem({
    super.key,
    required this.estoque,
    required this.tema,
    required this.itemId,
  });
  final Estoque estoque;
  final ControleTema tema;
  final int itemId;

  Future<void> _excluir(BuildContext context, Item i) async {
    final ok = await confirmar(
      context,
      titulo: 'Excluir ${i.nome}?',
      texto: 'O item, a foto e o histórico serão apagados.',
      acao: 'Excluir',
    );
    if (!ok || !context.mounted) return;
    Navigator.pop(context);
    await estoque.excluirItem(i.id!);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: estoque,
    builder: (context, _) {
      final i = estoque.item(itemId);
      if (i == null) return const Scaffold();
      final cores = Theme.of(context).colorScheme;
      final vencido = i.vencido(DateTime.now());
      return Scaffold(
        appBar: AppBar(
          title: Text(i.nome),
          actions: [
            IconButton(
              tooltip: 'Editar item',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      TelaFormulario(estoque: estoque, tema: tema, item: i),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Excluir item',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _excluir(context, i),
            ),
            BotaoTema(tema),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            FotoItem(estoque: estoque, item: i, altura: 200),
            if (i.descricao.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(i.descricao, style: const TextStyle(fontSize: 16)),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cores.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                spacing: 12,
                children: [
                  Row(
                    children: [
                      IconButton.outlined(
                        tooltip: 'Retirar 1',
                        icon: const Icon(Icons.remove),
                        onPressed: i.quantidade < 1
                            ? null
                            : () => estoque.movimentar(itemId, -1),
                      ),
                      Expanded(
                        child: Text(
                          '${formatarNumero(i.quantidade)} ${i.unidade}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: 'Adicionar 1',
                        icon: const Icon(Icons.add),
                        onPressed: () => estoque.movimentar(itemId, 1),
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          DialogoMovimentacao(estoque: estoque, item: i),
                    ),
                    child: const Text('Registrar entrada ou saída'),
                  ),
                  if (i.estoqueBaixo)
                    _Alerta(
                      'Abaixo do mínimo de '
                      '${formatarNumero(i.minimo)} ${i.unidade}',
                    ),
                  if (vencido)
                    _Alerta('Vencido em ${formatarData(i.validade!)}'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final (rotulo, valor) in [
              ('Local', estoque.nomeLocal(i.localId)),
              ('Categoria', i.categoria),
              ('Valor unitário', formatarCentavos(i.valorCentavos)),
              ('Valor em estoque', formatarCentavos(i.totalCentavos)),
              if (i.validade != null) ('Validade', formatarData(i.validade!)),
              if (i.risco.isNotEmpty) ('Classe de risco', i.risco),
            ])
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: cores.outlineVariant),
                  ),
                ),
                child: Row(
                  spacing: 16,
                  children: [
                    Text(
                      rotulo,
                      style: TextStyle(color: cores.onSurfaceVariant),
                    ),
                    Expanded(child: Text(valor, textAlign: TextAlign.end)),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Text(
              'Movimentações',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            FutureBuilder(
              future: estoque.movimentacoes(itemId),
              builder: (_, s) => Column(
                children: [
                  for (final m in s.data ?? const <Movimentacao>[])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.motivo),
                      subtitle: Text(formatarData(m.data)),
                      trailing: Text(
                        '${m.variacao > 0 ? '+' : '−'}'
                        '${formatarNumero(m.variacao.abs())}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  if (s.hasData && s.data!.isEmpty)
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Nenhuma ainda'),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Alerta extends StatelessWidget {
  const _Alerta(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cores.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        spacing: 8,
        children: [
          Icon(Icons.warning_amber, size: 20, color: cores.onErrorContainer),
          Expanded(
            child: Text(texto, style: TextStyle(color: cores.onErrorContainer)),
          ),
        ],
      ),
    );
  }
}

class DialogoMovimentacao extends StatefulWidget {
  const DialogoMovimentacao({
    super.key,
    required this.estoque,
    required this.item,
  });
  final Estoque estoque;
  final Item item;

  @override
  State<DialogoMovimentacao> createState() => _DialogoMovimentacaoState();
}

class _DialogoMovimentacaoState extends State<DialogoMovimentacao> {
  final _quantidade = TextEditingController();
  final _motivo = TextEditingController();
  bool _saida = true;
  String? _erro;

  @override
  void dispose() {
    _quantidade.dispose();
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final q = lerNumero(_quantidade.text);
    if (q == null || q <= 0) {
      setState(() => _erro = 'Informe uma quantidade');
      return;
    }
    final motivo = _motivo.text.trim();
    final ok = await widget.estoque.movimentar(
      widget.item.id!,
      _saida ? -q : q,
      motivo: motivo.isEmpty ? (_saida ? 'Saída' : 'Entrada') : motivo,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _erro = 'Não há essa quantidade em estoque');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.item.nome),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          SegmentedButton(
            segments: const [
              ButtonSegment(value: true, label: Text('Saída')),
              ButtonSegment(value: false, label: Text('Entrada')),
            ],
            selected: {_saida},
            onSelectionChanged: (s) => setState(() => _saida = s.first),
          ),
          TextField(
            controller: _quantidade,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantidade',
              suffixText: widget.item.unidade,
              errorText: _erro,
            ),
          ),
          TextField(
            controller: _motivo,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Motivo ou projeto (opcional)',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(onPressed: _salvar, child: const Text('Registrar')),
    ],
  );
}
