import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../estoque.dart';
import '../modelo.dart';
import '../tema.dart';
import 'ajustes.dart';
import 'comuns.dart';
import 'formulario.dart';
import 'item.dart';
import 'locais.dart';

class TelaInicio extends StatefulWidget {
  const TelaInicio({super.key, required this.estoque, required this.tema});
  final Estoque estoque;
  final ControleTema tema;

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  int _aba = 0;
  final _busca = TextEditingController();
  String? _categoria;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _cadastrar() async {
    final fonte = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (valor, icone, texto) in [
              ('camera', Icons.photo_camera_outlined, 'Tirar foto'),
              ('galeria', Icons.photo_library_outlined, 'Escolher da galeria'),
              ('digitar', Icons.edit_outlined, 'Digitar sem foto'),
            ])
              ListTile(
                leading: Icon(icone),
                title: Text(texto),
                onTap: () => Navigator.pop(c, valor),
              ),
          ],
        ),
      ),
    );
    if (fonte == null || !mounted) return;
    String? foto;
    if (fonte != 'digitar') {
      foto = await escolherFoto(
        context,
        fonte == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (foto == null || !mounted) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TelaFormulario(
          estoque: widget.estoque,
          tema: widget.tema,
          fotoNova: foto,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.estoque,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(const ['MeuLaboratorio', 'Locais', 'Ajustes'][_aba]),
        actions: [BotaoTema(widget.tema), const SizedBox(width: 4)],
      ),
      body: switch (_aba) {
        0 => _estoque(context),
        1 => AbaLocais(
          estoque: widget.estoque,
          abrir: (local) {
            _busca.text = local.nome;
            setState(() {
              _categoria = null;
              _aba = 0;
            });
          },
        ),
        _ => AbaAjustes(estoque: widget.estoque, tema: widget.tema),
      },
      floatingActionButton: switch (_aba) {
        0 => FloatingActionButton.extended(
          onPressed: _cadastrar,
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Cadastrar'),
        ),
        1 => FloatingActionButton.extended(
          onPressed: () => editarLocal(context, widget.estoque),
          icon: const Icon(Icons.add),
          label: const Text('Novo local'),
        ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Estoque',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            label: 'Locais',
          ),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Ajustes'),
        ],
      ),
    ),
  );

  Widget _estoque(BuildContext context) {
    final e = widget.estoque;
    final cores = Theme.of(context).colorScheme;
    final itens = e.buscar(_busca.text, categoria: _categoria);
    final total = itens.fold(0, (s, i) => s + i.totalCentavos);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _busca,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar nome, código ou local',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _busca.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_busca.clear),
                    ),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(28)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final c in [null, ...categorias])
                ChoiceChip(
                  label: Text(c ?? 'Todos'),
                  selected: _categoria == c,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _categoria = c),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  itens.length == 1 ? '1 item' : '${itens.length} itens',
                  style: TextStyle(color: cores.onSurfaceVariant),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'Valor total ${formatarCentavos(total)}',
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: itens.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      e.itens.isEmpty
                          ? 'Seu estoque está vazio. Toque em Cadastrar para '
                                'adicionar o primeiro item.'
                          : 'Nenhum item encontrado.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: itens.length,
                  itemBuilder: (_, n) => _linha(context, itens[n]),
                ),
        ),
      ],
    );
  }

  Widget _linha(BuildContext context, Item i) {
    final cores = Theme.of(context).colorScheme;
    final alerta = i.vencido(DateTime.now())
        ? 'Vencido'
        : i.estoqueBaixo
        ? 'Estoque baixo'
        : null;
    final apagado = TextStyle(fontSize: 14, color: cores.onSurfaceVariant);
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TelaItem(
            estoque: widget.estoque,
            tema: widget.tema,
            itemId: i.id!,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          spacing: 14,
          children: [
            FotoItem(estoque: widget.estoque, item: i, largura: 52, altura: 52),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    i.nome,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (i.descricao.isNotEmpty)
                    Text(
                      i.descricao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: apagado,
                    ),
                  Text(
                    widget.estoque.nomeLocal(i.localId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: apagado.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${formatarNumero(i.quantidade)} ${i.unidade}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: alerta == null ? cores.onSurface : cores.error,
                    ),
                  ),
                  if (alerta != null)
                    Text(
                      alerta,
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: 12, color: cores.error),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
