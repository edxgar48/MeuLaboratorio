# MeuLaboratorio

Aplicativo Android, em Flutter, para o inventário de um laboratório: componentes, módulos, sensores, ferramentas, equipamentos e reagentes.

- Cadastro com foto, quantidade, local, valor e estoque mínimo
- Validade e classe de risco para reagentes
- Histórico de entradas e saídas
- Backup em arquivo `.zip`
- Tema escuro por padrão, com botão para o claro

Os dados ficam só no celular. A identificação por foto com IA ainda não existe nesta versão, e o aplicativo não pede acesso à internet.

## Desenvolvimento

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Os testes usam SQLite no computador e não precisam de celular.

## Segurança

- Nenhuma chave de API ou de assinatura entra no código ou no repositório. O `.gitignore` bloqueia os arquivos comuns de segredos.
- O arquivo de backup contém somente o inventário e as fotos.
- O backup automático do Android para a nuvem está desligado. Use "Exportar backup" em Ajustes.
- Para assinar o APK, crie `android/key.properties` (ignorado pelo Git) com `storeFile`, `storePassword`, `keyAlias` e `keyPassword`. Sem ele, o APK usa a chave de depuração.
