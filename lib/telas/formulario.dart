import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../estoque.dart';
import '../modelo.dart';
import '../tema.dart';
import 'comuns.dart';

/// Devolve o caminho da foto escolhida, ou nulo se foi cancelada ou falhou.
Future<String?> escolherFoto(BuildContext context, ImageSource fonte) async {
  try {
    final f = await ImagePicker().pickImage(
      source: fonte,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return f?.path;
  } on PlatformException {
    if (context.mounted) {
      avisar(context, 'Não foi possível abrir a câmera ou a galeria.');
    }
    return null;
  }
}

class TelaFormulario extends StatefulWidget {
  const TelaFormulario({
    super.key,
    required this.estoque,
    required this.tema,
    this.item,
    this.fotoNova,
  });
  final Estoque estoque;
  final ControleTema tema;
  final Item? item;

  /// Caminho de uma foto recém-tirada, ainda não guardada no estoque.
  final String? fotoNova;

  @override
  State<TelaFormulario> createState() => _TelaFormularioState();
}

class _TelaFormularioState extends State<TelaFormulario> {
  final _form = GlobalKey<FormState>();
  late final Item? _original = widget.item;
  late final _nome = TextEditingController(text: _original?.nome);
  late final _descricao = TextEditingController(text: _original?.descricao);
  late final _quantidade = TextEditingController(
    text: formatarNumero(_original?.quantidade ?? 1),
  );
  late final _minimo = TextEditingController(
    text: formatarNumero(_original?.minimo ?? 0),
  );
  late final _valor = TextEditingController(
    text: _original == null || _original.valorCentavos == 0
        ? ''
        : (_original.valorCentavos / 100)
              .toStringAsFixed(2)
              .replaceAll('.', ','),
  );
  late final _risco = TextEditingController(text: _original?.risco);
  late String? _categoria = _original?.categoria;
  late String _unidade = _original?.unidade ?? 'un';
  late int? _localId = _original?.localId;
  late DateTime? _validade = _original?.validade;
  late String? _fotoNova = widget.fotoNova;
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_nome, _descricao, _quantidade, _minimo, _valor, _risco]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _novoLocal() async {
    final nome = await editarLocal(context, widget.estoque);
    if (nome == null || !mounted) return;
    setState(() {
      _localId = widget.estoque.locais.firstWhere((l) => l.nome == nome).id;
    });
  }

  Future<void> _escolherValidade() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _validade ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) setState(() => _validade = d);
  }

  Future<void> _salvar() async {
    if (_salvando || !_form.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      final reagente = _categoria == categoriaReagentes;
      await widget.estoque.salvarItem(
        Item(
          id: _original?.id,
          nome: _nome.text.trim(),
          categoria: _categoria!,
          descricao: _descricao.text.trim(),
          quantidade: lerNumero(_quantidade.text)!,
          unidade: _unidade,
          localId: _localId,
          valorCentavos: (lerNumero(_valor.text)! * 100).round(),
          minimo: lerNumero(_minimo.text)!,
          foto: _fotoNova == null
              ? _original?.foto
              : await widget.estoque.guardarFoto(_fotoNova!),
          validade: reagente ? _validade : null,
          risco: reagente ? _risco.text.trim() : '',
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      avisar(context, 'Não foi possível salvar: $e');
    }
  }

  String? _validarNumero(String? t) =>
      lerNumero(t ?? '') == null ? 'Número inválido' : null;

  @override
  Widget build(BuildContext context) {
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(
        title: Text(_original == null ? 'Novo item' : 'Editar item'),
        actions: [BotaoTema(widget.tema), const SizedBox(width: 4)],
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (_fotoNova != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_fotoNova!),
                    height: 180,
                    fit: BoxFit.cover,
                  ),
                )
              else if (_original?.foto != null)
                FotoItem(
                  estoque: widget.estoque,
                  item: _original!,
                  altura: 180,
                ),
              Row(
                spacing: 8,
                children: [
                  for (final (fonte, icone, texto) in [
                    (ImageSource.camera, Icons.photo_camera_outlined, 'Câmera'),
                    (
                      ImageSource.gallery,
                      Icons.photo_library_outlined,
                      'Galeria',
                    ),
                  ])
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Icon(icone),
                        label: Text(texto),
                        onPressed: () async {
                          final f = await escolherFoto(context, fonte);
                          if (f != null && mounted) {
                            setState(() => _fotoNova = f);
                          }
                        },
                      ),
                    ),
                ],
              ),
              TextFormField(
                controller: _nome,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nome ou código'),
                validator: (t) =>
                    (t ?? '').trim().isEmpty ? 'Informe o nome' : null,
              ),
              DropdownButtonFormField<String>(
                initialValue: _categoria,
                decoration: const InputDecoration(labelText: 'Categoria'),
                items: [
                  for (final c in categorias)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (c) => setState(() => _categoria = c),
                validator: (c) => c == null ? 'Escolha a categoria' : null,
              ),
              TextFormField(
                controller: _descricao,
                minLines: 2,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Descrição'),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _quantidade,
                      keyboardType: decimal,
                      decoration: const InputDecoration(
                        labelText: 'Quantidade',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _unidade,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Unidade'),
                      items: [
                        for (final u in {...unidades, _unidade})
                          DropdownMenuItem(value: u, child: Text(u)),
                      ],
                      onChanged: (u) => setState(() => _unidade = u!),
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      key: ValueKey(_localId),
                      initialValue: _localId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Local'),
                      items: [
                        const DropdownMenuItem(child: Text('Sem local')),
                        for (final l in widget.estoque.locais)
                          DropdownMenuItem(
                            value: l.id,
                            child: Text(
                              l.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => _localId = v,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Novo local',
                    icon: const Icon(Icons.add),
                    onPressed: _novoLocal,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _valor,
                      keyboardType: decimal,
                      decoration: const InputDecoration(
                        labelText: 'Valor unitário',
                        prefixText: r'R$ ',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      controller: _minimo,
                      keyboardType: decimal,
                      decoration: const InputDecoration(
                        labelText: 'Estoque mínimo',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                ],
              ),
              if (_categoria == categoriaReagentes) ...[
                TextFormField(
                  controller: _risco,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Classe de risco',
                    hintText: 'Inflamável, corrosivo, tóxico',
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    _validade == null
                        ? 'Definir validade'
                        : 'Validade: ${formatarData(_validade!)}',
                  ),
                  onPressed: _escolherValidade,
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Salvar no estoque'),
          ),
        ),
      ),
    );
  }
}
