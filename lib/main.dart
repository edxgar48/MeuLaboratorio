import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'estoque.dart';
import 'tema.dart';
import 'telas/inicio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  final estoque = await Estoque.abrir(
    fabrica: databaseFactory,
    caminhoBanco: p.join(await getDatabasesPath(), 'estoque.db'),
    pastaFotos: Directory(p.join(docs.path, 'fotos')),
  );
  final tema = ControleTema(await SharedPreferences.getInstance());
  runApp(MeuLaboratorio(estoque: estoque, tema: tema));
}

class MeuLaboratorio extends StatelessWidget {
  const MeuLaboratorio({super.key, required this.estoque, required this.tema});
  final Estoque estoque;
  final ControleTema tema;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: tema,
    builder: (_, modo, _) => MaterialApp(
      title: 'MeuLaboratorio',
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: criarTema(Brightness.light),
      darkTheme: criarTema(Brightness.dark),
      themeMode: modo,
      home: TelaInicio(estoque: estoque, tema: tema),
    ),
  );
}
