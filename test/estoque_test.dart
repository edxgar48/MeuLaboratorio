import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_laboratorio/estoque.dart';
import 'package:meu_laboratorio/modelo.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late Estoque e;

  Future<Estoque> abrir(String nome) => Estoque.abrir(
    fabrica: databaseFactoryFfi,
    caminhoBanco: p.join(dir.path, '$nome.db'),
    pastaFotos: Directory(p.join(dir.path, nome)),
  );

  Future<String> fotoGuardada(Estoque e) async {
    final f = File(p.join(dir.path, 'camera.jpg'));
    await f.writeAsBytes([1, 2, 3]);
    return e.guardarFoto(f.path);
  }

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lab');
    e = await abrir('a');
  });
  tearDown(() async {
    await e.fechar();
    await dir.delete(recursive: true);
  });

  test('lê números no padrão brasileiro', () {
    expect(lerNumero('4,50'), 4.5);
    expect(lerNumero('4.50'), 4.5);
    expect(lerNumero(r'R$ 1.234,50'), 1234.5);
    expect(lerNumero('1.234'), 1234);
    expect(lerNumero('0.125'), 0.125);
    expect(lerNumero(''), 0);
    expect(lerNumero('-3'), isNull);
    expect(lerNumero('abc'), isNull);
  });

  test('salva, busca sem acento e persiste ao reabrir', () async {
    await e.salvarLocal(const Local(nome: 'Armário Q1'));
    final local = e.locais.single.id;
    await e.salvarItem(
      Item(
        nome: 'Álcool isopropílico',
        categoria: 'Reagentes',
        quantidade: 2,
        localId: local,
        valorCentavos: 3200,
        validade: DateTime(2027, 5, 10),
        risco: 'Inflamável',
      ),
    );
    await e.salvarItem(const Item(nome: 'DHT22', categoria: 'Sensores'));
    expect(e.buscar('alcool').single.nome, 'Álcool isopropílico');
    expect(e.buscar('armario').length, 1);
    expect(e.buscar('', categoria: 'Sensores').single.nome, 'DHT22');
    await e.fechar();
    e = await abrir('a');
    final i = e.buscar('alcool').single;
    expect(i.totalCentavos, 6400);
    expect(i.validade, DateTime(2027, 5, 10));
    expect(i.vencido(DateTime(2027, 5, 10, 12)), isFalse);
    expect(i.vencido(DateTime(2027, 5, 11)), isTrue);
  });

  test(
    'movimentações somam toques rápidos e barram estoque negativo',
    () async {
      final id = await e.salvarItem(
        const Item(nome: 'LM7805', categoria: 'Componentes', quantidade: 5),
      );
      final t = DateTime(2027);
      await e.movimentar(id, -1, agora: t);
      await e.movimentar(id, -1, agora: t.add(const Duration(seconds: 5)));
      await e.movimentar(id, -1, agora: t.add(const Duration(minutes: 10)));
      expect(await e.movimentar(id, -3, motivo: 'Projeto'), isFalse);
      expect(e.item(id)!.quantidade, 2);
      final m = await e.movimentacoes(id);
      expect(m.map((x) => x.variacao), [-1, -2, 5]);
      await e.movimentar(id, 1, agora: t.add(const Duration(minutes: 10)));
      expect((await e.movimentacoes(id)).length, 2);
    },
  );

  test('editar a quantidade registra a diferença', () async {
    final id = await e.salvarItem(
      const Item(nome: 'A', categoria: 'Módulos', quantidade: 5),
    );
    await e.salvarItem(
      Item(id: id, nome: 'B', categoria: 'Módulos', quantidade: 3),
    );
    expect((await e.movimentacoes(id)).first.variacao, -2);
    expect(e.item(id)!.nome, 'B');
  });

  test('excluir local mantém os itens; nome repetido é recusado', () async {
    await e.salvarLocal(const Local(nome: 'Gaveta A1'));
    expect(await e.salvarLocal(const Local(nome: 'gaveta a1')), isFalse);
    final l = e.locais.single.id!;
    final id = await e.salvarItem(
      Item(nome: 'X', categoria: 'Módulos', localId: l),
    );
    await e.excluirLocal(l);
    expect(e.item(id)!.localId, isNull);
  });

  test('excluir item apaga a foto e o histórico', () async {
    final foto = await fotoGuardada(e);
    final id = await e.salvarItem(
      Item(nome: 'X', categoria: 'Módulos', quantidade: 1, foto: foto),
    );
    final f = e.arquivoFoto(e.item(id)!)!;
    expect(f.existsSync(), isTrue);
    await e.excluirItem(id);
    expect(f.existsSync(), isFalse);
    expect(await e.movimentacoes(id), isEmpty);
  });

  test('backup vai e volta com fotos, locais e histórico', () async {
    await e.salvarLocal(const Local(nome: 'Bancada', grupo: 'Sala'));
    final id = await e.salvarItem(
      Item(
        nome: 'Multímetro',
        categoria: 'Equipamentos',
        quantidade: 1,
        localId: e.locais.single.id,
        foto: await fotoGuardada(e),
      ),
    );
    final zip = File(p.join(dir.path, 'b.zip'));
    await e.exportar(zip);

    final b = await abrir('b');
    addTearDown(b.fechar);
    await b.salvarItem(const Item(nome: 'Antigo', categoria: 'Módulos'));
    await b.restaurar(zip);
    final i = b.itens.single;
    expect(i.nome, 'Multímetro');
    expect(b.nomeLocal(i.localId), 'Bancada');
    expect(b.arquivoFoto(i)!.readAsBytesSync(), [1, 2, 3]);
    expect((await b.movimentacoes(id)).single.motivo, 'Cadastro');
  });

  test('backup contém somente o inventário', () async {
    final zip = File(p.join(dir.path, 'b.zip'));
    await e.exportar(zip);
    final a = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    expect(a.files.map((f) => f.name), ['dados.json']);
    final dados = jsonDecode(utf8.decode(a.files.single.readBytes()!)) as Map;
    expect(dados.keys, {
      'app',
      'versao',
      'criado_em',
      'locais',
      'itens',
      'movimentacoes',
    });
  });

  test('backup inválido ou danificado não altera o estoque', () async {
    await e.salvarItem(
      Item(nome: 'X', categoria: 'Módulos', foto: await fotoGuardada(e)),
    );
    final f = File(p.join(dir.path, 'ruim.zip'));
    Future<void> falha() async {
      await expectLater(e.restaurar(f), throwsA(isA<BackupInvalido>()));
      expect(e.itens.single.nome, 'X');
      expect(e.arquivoFoto(e.itens.single)!.existsSync(), isTrue);
      expect(e.pastaFotos.listSync().length, 1);
    }

    await f.writeAsString('não é zip');
    await falha();

    final z = ZipFileEncoder()..create(f.path);
    z
      ..addArchiveFile(
        ArchiveFile.string(
          'dados.json',
          jsonEncode({
            'app': 'MeuLaboratorio',
            'versao': 1,
            'locais': <Object>[],
            'itens': [
              {'id': 1, 'categoria': 'Módulos'},
            ],
            'movimentacoes': <Object>[],
          }),
        ),
      )
      ..addArchiveFile(ArchiveFile.string('fotos/ok.jpg', 'x'))
      ..addArchiveFile(ArchiveFile.string('fotos/../../fora.jpg', 'x'));
    await z.close();
    await falha();
    expect(File(p.join(dir.path, 'fora.jpg')).existsSync(), isFalse);
  });
}
