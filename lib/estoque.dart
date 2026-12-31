import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'modelo.dart';

class BackupInvalido implements Exception {
  const BackupInvalido(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Guarda o inventário em SQLite, mais uma pasta de fotos, e avisa as telas
/// quando algo muda.
class Estoque extends ChangeNotifier {
  Estoque._(this._db, this.pastaFotos);

  static const _versaoBackup = 1;
  static const _ajusteRapido = 'Ajuste rápido';
  static const _janelaAjuste = Duration(minutes: 2);
  static final _nomeFoto = RegExp(r'^[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$');

  final Database _db;
  final Directory pastaFotos;

  List<Item> itens = const [];
  List<Local> locais = const [];

  static Future<Estoque> abrir({
    required DatabaseFactory fabrica,
    required String caminhoBanco,
    required Directory pastaFotos,
  }) async {
    await pastaFotos.create(recursive: true);
    final db = await fabrica.openDatabase(
      caminhoBanco,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _criar,
      ),
    );
    final e = Estoque._(db, pastaFotos);
    await e._recarregar();
    return e;
  }

  static Future<void> _criar(Database db, int _) async {
    await db.execute('''
      CREATE TABLE locais (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL UNIQUE COLLATE NOCASE,
        grupo TEXT NOT NULL DEFAULT '')''');
    await db.execute('''
      CREATE TABLE itens (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        categoria TEXT NOT NULL,
        descricao TEXT NOT NULL DEFAULT '',
        quantidade REAL NOT NULL DEFAULT 0 CHECK (quantidade >= 0),
        unidade TEXT NOT NULL DEFAULT 'un',
        local_id INTEGER REFERENCES locais(id) ON DELETE SET NULL,
        valor_centavos INTEGER NOT NULL DEFAULT 0,
        minimo REAL NOT NULL DEFAULT 0,
        foto TEXT,
        validade TEXT,
        risco TEXT NOT NULL DEFAULT '')''');
    await db.execute('''
      CREATE TABLE movimentacoes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL REFERENCES itens(id) ON DELETE CASCADE,
        variacao REAL NOT NULL,
        motivo TEXT NOT NULL DEFAULT '',
        data TEXT NOT NULL)''');
    await db.execute('CREATE INDEX mov_item ON movimentacoes(item_id)');
  }

  Future<void> fechar() => _db.close();

  Future<void> _recarregar() async {
    itens = [for (final m in await _db.query('itens')) Item.deMapa(m)]
      ..sort((a, b) => normalizar(a.nome).compareTo(normalizar(b.nome)));
    locais = [for (final m in await _db.query('locais')) Local.deMapa(m)]
      ..sort((a, b) => normalizar(a.nome).compareTo(normalizar(b.nome)));
    notifyListeners();
  }

  Item? item(int id) => itens.where((i) => i.id == id).firstOrNull;

  String nomeLocal(int? id) =>
      locais.where((l) => l.id == id).firstOrNull?.nome ?? 'Sem local';

  File? arquivoFoto(Item i) =>
      i.foto == null ? null : File(p.join(pastaFotos.path, i.foto!));

  List<Item> buscar(String texto, {String? categoria}) {
    final t = normalizar(texto.trim());
    return [
      for (final i in itens)
        if ((categoria == null || i.categoria == categoria) &&
            normalizar('${i.nome} ${i.descricao} ${nomeLocal(i.localId)}')
                .contains(t))
          i,
    ];
  }

  // Itens

  /// Cria ou atualiza. Se a quantidade mudou, registra a diferença.
  Future<int> salvarItem(Item novo) async {
    final id = await _db.transaction((t) async {
      final mapa = novo.paraMapa();
      if (novo.id == null) {
        final id = await t.insert('itens', mapa);
        if (novo.quantidade > 0) {
          await _registrar(t, id, novo.quantidade, 'Cadastro');
        }
        return id;
      }
      final atual = await t.query(
        'itens',
        where: 'id = ?',
        whereArgs: [novo.id],
      );
      final antes = (atual.single['quantidade'] as num).toDouble();
      await t.update('itens', mapa, where: 'id = ?', whereArgs: [novo.id]);
      if (antes != novo.quantidade) {
        await _registrar(
          t,
          novo.id!,
          _arredondar(novo.quantidade - antes),
          'Correção no cadastro',
        );
      }
      return novo.id!;
    });
    await _recarregar();
    await _limparFotos();
    return id;
  }

  Future<void> excluirItem(int id) async {
    await _db.delete('itens', where: 'id = ?', whereArgs: [id]);
    await _recarregar();
    await _limparFotos();
  }

  /// Entrada (positiva) ou saída (negativa). Devolve falso, sem gravar nada,
  /// se a saída for maior que o estoque. Sem [motivo], toques seguidos nos
  /// botões + e − viram uma única movimentação.
  Future<bool> movimentar(
    int itemId,
    double variacao, {
    String? motivo,
    DateTime? agora,
  }) async {
    final quando = agora ?? DateTime.now();
    final ok = await _db.transaction((t) async {
      final linhas = await t.query(
        'itens',
        where: 'id = ?',
        whereArgs: [itemId],
      );
      if (linhas.isEmpty) return false;
      final nova = _arredondar((linhas.single['quantidade'] as num) + variacao);
      if (nova < 0) return false;
      await t.update(
        'itens',
        {'quantidade': nova},
        where: 'id = ?',
        whereArgs: [itemId],
      );
      if (motivo != null) {
        await _registrar(t, itemId, variacao, motivo, quando);
        return true;
      }
      final ultima = await t.query(
        'movimentacoes',
        where: 'item_id = ?',
        whereArgs: [itemId],
        orderBy: 'id DESC',
        limit: 1,
      );
      final u = ultima.firstOrNull;
      if (u == null ||
          u['motivo'] != _ajusteRapido ||
          quando.difference(DateTime.parse(u['data'] as String)) >
              _janelaAjuste) {
        await _registrar(t, itemId, variacao, _ajusteRapido, quando);
        return true;
      }
      final soma = _arredondar((u['variacao'] as num) + variacao);
      if (soma == 0) {
        await t.delete('movimentacoes', where: 'id = ?', whereArgs: [u['id']]);
      } else {
        await t.update(
          'movimentacoes',
          {'variacao': soma, 'data': quando.toIso8601String()},
          where: 'id = ?',
          whereArgs: [u['id']],
        );
      }
      return true;
    });
    await _recarregar();
    return ok;
  }

  static double _arredondar(num n) => (n * 1000).round() / 1000;

  static Future<void> _registrar(
    DatabaseExecutor t,
    int itemId,
    double variacao,
    String motivo, [
    DateTime? quando,
  ]) => t.insert('movimentacoes', {
    'item_id': itemId,
    'variacao': variacao,
    'motivo': motivo,
    'data': (quando ?? DateTime.now()).toIso8601String(),
  });

  Future<List<Movimentacao>> movimentacoes(int itemId) async => [
    for (final m in await _db.query(
      'movimentacoes',
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'id DESC',
    ))
      Movimentacao.deMapa(m),
  ];

  // Locais

  /// Devolve falso se já existe outro local com o mesmo nome.
  Future<bool> salvarLocal(Local l) async {
    try {
      if (l.id == null) {
        await _db.insert('locais', l.paraMapa());
      } else {
        await _db.update(
          'locais',
          l.paraMapa(),
          where: 'id = ?',
          whereArgs: [l.id],
        );
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) return false;
      rethrow;
    }
    await _recarregar();
    return true;
  }

  /// Os itens guardados ali continuam no estoque, sem local.
  Future<void> excluirLocal(int id) async {
    await _db.delete('locais', where: 'id = ?', whereArgs: [id]);
    await _recarregar();
  }

  // Fotos

  Future<String> guardarFoto(String origem) async {
    final ext = p.extension(origem).toLowerCase();
    final nome =
        'foto_${DateTime.now().microsecondsSinceEpoch}'
        '${_nomeFoto.hasMatch('x$ext') ? ext : '.jpg'}';
    await File(origem).copy(p.join(pastaFotos.path, nome));
    return nome;
  }

  /// Apaga as fotos que nenhum item usa mais.
  Future<void> _limparFotos() async {
    final usadas = {for (final i in itens) i.foto};
    await for (final f in pastaFotos.list()) {
      if (f is File && !usadas.contains(p.basename(f.path))) await f.delete();
    }
  }

  // Backup

  Future<void> exportar(File destino) async {
    final dados = {
      'app': 'MeuLaboratorio',
      'versao': _versaoBackup,
      'criado_em': DateTime.now().toIso8601String(),
      'locais': await _db.query('locais'),
      'itens': await _db.query('itens'),
      'movimentacoes': await _db.query('movimentacoes'),
    };
    final zip = ZipFileEncoder()..create(destino.path);
    zip.addArchiveFile(ArchiveFile.string('dados.json', jsonEncode(dados)));
    for (final i in itens) {
      final f = arquivoFoto(i);
      if (f != null && await f.exists()) {
        await zip.addFile(f, 'fotos/${i.foto}');
      }
    }
    await zip.close();
  }

  /// Substitui todo o inventário pelo do arquivo. Se o arquivo tiver algum
  /// problema, lança [BackupInvalido] e o inventário atual fica como estava.
  Future<void> restaurar(File origem) async {
    final entrada = InputFileStream(origem.path);
    final novas = <String, String>{};
    try {
      final Archive zip;
      final Map<String, Object?> dados;
      try {
        zip = ZipDecoder().decodeStream(entrada);
        dados = jsonDecode(
          utf8.decode(zip.findFile('dados.json')!.readBytes()!),
        ) as Map<String, Object?>;
      } catch (_) {
        throw const BackupInvalido(
          'Este arquivo não é um backup do MeuLaboratorio.',
        );
      }
      if (dados['app'] != 'MeuLaboratorio') {
        throw const BackupInvalido(
          'Este arquivo não é um backup do MeuLaboratorio.',
        );
      }
      if (dados['versao'] != _versaoBackup) {
        throw const BackupInvalido(
          'Este backup foi feito por uma versão mais nova do aplicativo.',
        );
      }
      try {
        // As fotos entram com nomes novos, para não tocar nas atuais.
        final marca = DateTime.now().microsecondsSinceEpoch;
        for (final f in zip.files) {
          final nome = p.posix.basename(f.name);
          if (!f.isFile ||
              f.name != 'fotos/$nome' ||
              !_nomeFoto.hasMatch(nome)) {
            continue;
          }
          final novo = 'r${marca}_${novas.length}${p.extension(nome)}';
          novas[nome] = novo;
          await File(p.join(pastaFotos.path, novo))
              .writeAsBytes(f.readBytes()!);
        }
        List<Map<String, Object?>> lista(String chave) =>
            (dados[chave] as List).cast<Map<String, Object?>>();
        await _db.transaction((t) async {
          await t.delete('movimentacoes');
          await t.delete('itens');
          await t.delete('locais');
          for (final l in lista('locais')) {
            await t.insert('locais', Local.deMapa(l).paraMapa());
          }
          for (final i in lista('itens')) {
            await t.insert('itens', {
              ...Item.deMapa(i).paraMapa(),
              'foto': novas[i['foto']],
            });
          }
          for (final linha in lista('movimentacoes')) {
            final m = Movimentacao.deMapa(linha);
            await _registrar(t, m.itemId, m.variacao, m.motivo, m.data);
          }
        });
      } catch (_) {
        for (final n in novas.values) {
          final f = File(p.join(pastaFotos.path, n));
          if (await f.exists()) await f.delete();
        }
        throw const BackupInvalido(
          'O backup está danificado. Seu estoque atual não foi alterado.',
        );
      }
    } finally {
      await entrada.close();
    }
    await _recarregar();
    await _limparFotos();
  }
}
