import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../estoque.dart';
import '../tema.dart';
import 'comuns.dart';

class AbaAjustes extends StatefulWidget {
  const AbaAjustes({super.key, required this.estoque, required this.tema});
  final Estoque estoque;
  final ControleTema tema;

  @override
  State<AbaAjustes> createState() => _AbaAjustesState();
}

class _AbaAjustesState extends State<AbaAjustes> {
  bool _ocupado = false;

  Future<void> _executar(Future<String?> Function(File temp) tarefa) async {
    setState(() => _ocupado = true);
    final temp = File(
      p.join((await getTemporaryDirectory()).path, 'backup.zip'),
    );
    String? aviso;
    try {
      aviso = await tarefa(temp);
    } on BackupInvalido catch (e) {
      aviso = e.mensagem;
    } catch (e) {
      aviso = 'Não foi possível concluir: $e';
    } finally {
      if (await temp.exists()) await temp.delete();
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (aviso != null) avisar(context, aviso);
  }

  Future<void> _exportar() => _executar((temp) async {
    await widget.estoque.exportar(temp);
    final data = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final destino = await FilePicker.saveFile(
      fileName: 'MeuLaboratorio-$data.zip',
      bytes: await temp.readAsBytes(),
      mimeType: 'application/zip',
    );
    return destino == null ? null : 'Backup salvo';
  });

  Future<void> _restaurar() async {
    final ok = await confirmar(
      context,
      titulo: 'Restaurar backup?',
      texto:
          'O estoque atual será substituído pelo do arquivo. Isso não pode '
          'ser desfeito. Se tiver dúvida, exporte um backup antes.',
      acao: 'Escolher arquivo',
    );
    if (!ok) return;
    await _executar((temp) async {
      final arquivo = await FilePicker.pickFile();
      if (arquivo == null) return null;
      await temp.writeAsBytes(await arquivo.xFile.readAsBytes());
      await widget.estoque.restaurar(temp);
      return 'Backup restaurado';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        t,
        style: TextStyle(color: cores.primary, fontWeight: FontWeight.w500),
      ),
    );
    return ListView(
      children: [
        if (_ocupado) const LinearProgressIndicator(),
        titulo('Aparência'),
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode_outlined),
          title: const Text('Tema escuro'),
          value: widget.tema.escuro,
          onChanged: (_) => widget.tema.alternar(),
        ),
        titulo('Seus dados'),
        ListTile(
          enabled: !_ocupado,
          leading: const Icon(Icons.file_download_outlined),
          title: const Text('Exportar backup'),
          subtitle: const Text('Salva itens, fotos e locais em um arquivo'),
          onTap: _exportar,
        ),
        ListTile(
          enabled: !_ocupado,
          leading: const Icon(Icons.file_upload_outlined),
          title: const Text('Restaurar backup'),
          subtitle: const Text('Recupera o estoque de um arquivo salvo'),
          onTap: _restaurar,
        ),
      ],
    );
  }
}
