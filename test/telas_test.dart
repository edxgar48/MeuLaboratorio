import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_laboratorio/estoque.dart';
import 'package:meu_laboratorio/main.dart';
import 'package:meu_laboratorio/modelo.dart';
import 'package:meu_laboratorio/tema.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late Estoque e;
  late ControleTema tema;

  setUpAll(sqfliteFfiInit);

  Future<void> montar(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('lab');
      e = await Estoque.abrir(
        fabrica: databaseFactoryFfi,
        caminhoBanco: p.join(dir.path, 'a.db'),
        pastaFotos: Directory(p.join(dir.path, 'fotos')),
      );
      tema = ControleTema(await SharedPreferences.getInstance());
      await e.salvarLocal(const Local(nome: 'Gaveta A3', grupo: 'Gaveteiro'));
      await e.salvarItem(
        Item(
          nome: 'LM7805',
          categoria: 'Componentes',
          descricao: 'Regulador de tensão 5 V',
          quantidade: 1,
          minimo: 5,
          valorCentavos: 350,
          localId: e.locais.single.id,
        ),
      );
    });
    addTearDown(() async {
      await e.fechar();
      await dir.delete(recursive: true);
    });
    await t.pumpWidget(MeuLaboratorio(estoque: e, tema: tema));
    await t.pumpAndSettle();
  }

  /// Deixa o banco (assíncrono de verdade) terminar e redesenha.
  Future<void> esperar(WidgetTester t) async {
    for (var n = 0; n < 5; n++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await t.pumpAndSettle();
    }
  }

  Brightness brilho(WidgetTester t) =>
      Theme.of(t.element(find.byType(NavigationBar))).brightness;

  testWidgets('abre no escuro e o botão troca e guarda o tema', (t) async {
    await montar(t);
    expect(brilho(t), Brightness.dark);
    await t.tap(find.byTooltip('Mudar para tema claro'));
    await t.pumpAndSettle();
    expect(brilho(t), Brightness.light);
    final prefs = await SharedPreferences.getInstance();
    expect(ControleTema(prefs).escuro, isFalse);
  });

  testWidgets('cadastra um reagente sem foto', (t) async {
    await montar(t);
    await t.tap(find.text('Cadastrar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Digitar sem foto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar no estoque'));
    await t.pumpAndSettle();
    expect(find.text('Informe o nome'), findsOneWidget);

    await t.enterText(
      find.widgetWithText(TextFormField, 'Nome ou código'),
      'Acetona',
    );
    expect(find.text('Classe de risco'), findsNothing);
    await t.tap(find.text('Categoria'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reagentes').last);
    await t.pumpAndSettle();
    expect(find.text('Classe de risco'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextFormField, 'Valor unitário'),
      '12,50',
    );
    await t.tap(find.text('Salvar no estoque'));
    await esperar(t);
    expect(find.text('Acetona'), findsOneWidget);
    expect(e.buscar('acetona').single.valorCentavos, 1250);
  });

  testWidgets('ajusta a quantidade na tela do item', (t) async {
    await montar(t);
    expect(find.text('Estoque baixo'), findsOneWidget);
    await t.tap(find.text('LM7805'));
    await esperar(t);
    expect(find.text('Abaixo do mínimo de 5 un'), findsOneWidget);
    await t.tap(find.byTooltip('Adicionar 1'));
    await esperar(t);
    expect(find.text('2 un'), findsOneWidget);
    await t.tap(find.text('Registrar entrada ou saída'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Quantidade'), '9');
    await t.tap(find.text('Registrar'));
    await esperar(t);
    expect(find.text('Não há essa quantidade em estoque'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('locais e ajustes abrem, também com letra grande', (t) async {
    await montar(t);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await t.tap(find.text('Locais'));
    await t.pumpAndSettle();
    expect(find.text('1 item: LM7805'), findsOneWidget);
    await t.tap(find.text('Ajustes'));
    await t.pumpAndSettle();
    expect(find.text('Exportar backup'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
