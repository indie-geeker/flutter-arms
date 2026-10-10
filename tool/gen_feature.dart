import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';

/// Generates one working REST list flow. All preconditions precede file writes.
void main(List<String> arguments) {
  try {
    final parser = ArgParser()
      ..addOption('name', abbr: 'n', mandatory: true)
      ..addOption('guard', allowed: ['auth', 'public'], defaultsTo: 'auth');
    final args = parser.parse(arguments);
    final name = args['name'] as String;
    if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(name) ||
        _dartKeywords.contains(name)) {
      throw const FormatException(
        'Use snake_case without Dart keywords or path separators',
      );
    }
    final root = Directory.current.absolute;
    final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
    final package = RegExp(
      r'^name:\s*([a-z][a-z0-9_]*)\s*$',
      multiLine: true,
    ).firstMatch(pubspec)?.group(1);
    if (package == null) {
      throw const FormatException('Run from the project root');
    }
    final feature = 'lib/features/$name';
    final tests = 'test/features/$name';
    if (Directory(feature).existsSync() || Directory(tests).existsSync()) {
      throw const FormatException('Feature or test directory already exists');
    }
    final title = name
        .split('_')
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join();
    final camel = '${title[0].toLowerCase()}${title.substring(1)}';
    final routerFile = File('lib/app/app_router.dart');
    final router = routerFile.readAsStringSync();
    const marker = 'return <AutoRoute>[';
    if (marker.allMatches(router).length != 1 ||
        !router.contains("part 'app_router.gr.dart';") ||
        (args['guard'] == 'auth' && !router.contains('AuthGuard _authGuard'))) {
      throw const FormatException(
        'Unsupported AppRouter structure; no files written',
      );
    }
    final translations = <String, Map<String, dynamic>>{};
    for (final locale in ['en', 'zh']) {
      final path = 'lib/i18n/$locale.i18n.json';
      final json =
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
      if (json.containsKey(camel)) {
        throw const FormatException('Translation key already exists');
      }
      json[camel] = {'title': name.replaceAll('_', ' ')};
      translations[path] = json;
    }
    final pageImport =
        "import 'package:$package/features/$name/presentation/${name}_page.dart';";
    final guard = args['guard'] == 'auth'
        ? ', guards: <AutoRouteGuard>[_authGuard]'
        : '';
    var updatedRouter = router.replaceFirst(
      marker,
      "$marker\n      AutoRoute(page: ${title}Route.page, path: '/${name.replaceAll('_', '-')}'$guard),",
    );
    updatedRouter = '$pageImport\n$updatedRouter';
    final planned = <String, String>{
      for (final entry in _templates.entries)
        '${entry.key.startsWith('test/') ? tests : feature}/${entry.key.replaceFirst(RegExp('^(lib|test)/'), '').replaceAll('@name@', name)}':
            entry.value
                .replaceAll('@name@', name)
                .replaceAll('@Class@', title)
                .replaceAll('@camel@', camel)
                .replaceAll('@pkg@', package)
                .replaceAll(
                  '@authExtra@',
                  args['guard'] == 'public'
                      ? "  @Extra({'requiresAuth': false})\n"
                      : '',
                ),
      'lib/app/app_router.dart': updatedRouter,
      for (final entry in translations.entries)
        entry.key:
            '${const JsonEncoder.withIndent('  ').convert(entry.value)}\n',
    };
    // Keep rollback scoped to this invocation; never delete user directories.
    final originals = <String, String?>{};
    try {
      for (final entry in planned.entries) {
        final file = File(entry.key);
        originals[entry.key] = file.existsSync()
            ? file.readAsStringSync()
            : null;
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(
          entry.key.endsWith('.dart') ? _sortImports(entry.value) : entry.value,
        );
      }
    } on Object {
      for (final entry in originals.entries) {
        final file = File(entry.key);
        if (entry.value == null) {
          if (file.existsSync()) file.deleteSync();
        } else {
          file.writeAsStringSync(entry.value!);
        }
      }
      rethrow;
    }
    stdout.writeln(
      'Generated $feature (8 source files + 2 tests). Route: /${name.replaceAll('_', '-')} (${args['guard']}).',
    );
    stdout.writeln(
      'Next: tool/gen.sh && tool/test.sh. Implement GET /$name in your backend; no mock success is invented.',
    );
  } on Object catch (error) {
    stderr.writeln('Feature generation failed: $error');
    exitCode = 1;
  }
}

String _sortImports(String source) {
  final imports = RegExp(
    r'^import [^\n]+;\n',
    multiLine: true,
  ).allMatches(source).map((m) => m[0]!.trim()).toList()..sort();
  if (imports.isEmpty) return source;
  return '${imports.join('\n')}\n\n${source.replaceAll(RegExp(r"^import [^\n]+;\n", multiLine: true), '').trimLeft()}';
}

const _templates = <String, String>{
  'lib/domain/entities/@name@_item.dart': '''
/// Backend-independent value consumed by the UI.
class @Class@Item {
  const @Class@Item({required this.id, required this.title});
  final String id;
  final String title;
}
''',
  'lib/domain/repositories/@name@_repository.dart': '''
import 'package:@pkg@/core/result/result.dart';
import 'package:@pkg@/features/@name@/domain/entities/@name@_item.dart';

/// Backend replacement and test seam.
// ignore: one_member_abstracts
abstract interface class @Class@Repository {
  Future<Result<List<@Class@Item>>> getItems();
}
''',
  'lib/data/models/@name@_dto.dart': r'''
import 'package:@pkg@/features/@name@/domain/entities/@name@_item.dart';
import 'package:json_annotation/json_annotation.dart';

part '@name@_dto.g.dart';

@JsonSerializable()
class @Class@Dto {
  const @Class@Dto({required this.id, required this.title});
  factory @Class@Dto.fromJson(Map<String, dynamic> json) => _$@Class@DtoFromJson(json);
  final String id;
  final String title;
  Map<String, dynamic> toJson() => _$@Class@DtoToJson(this);
  @Class@Item toEntity() => @Class@Item(id: id, title: title);
}
''',
  'lib/data/@name@_api.dart': '''
import 'package:dio/dio.dart';
import 'package:@pkg@/features/@name@/data/models/@name@_dto.dart';
import 'package:retrofit/retrofit.dart';

part '@name@_api.g.dart';

@RestApi()
// ignore: one_member_abstracts
abstract class @Class@Api {
  factory @Class@Api(Dio dio, {String? baseUrl}) = _@Class@Api;
  @GET('/@name@')
@authExtra@  Future<List<@Class@Dto>> getItems();
}
''',
  'lib/data/@name@_repository.dart': '''
import 'package:@pkg@/core/error/app_exception.dart';
import 'package:@pkg@/core/error/failure.dart';
import 'package:@pkg@/core/network/dio_ext.dart';
import 'package:@pkg@/core/result/result.dart';
import 'package:@pkg@/features/@name@/data/@name@_api.dart';
import 'package:@pkg@/features/@name@/domain/entities/@name@_item.dart';
import 'package:@pkg@/features/@name@/domain/repositories/@name@_repository.dart';

class @Class@RepositoryImpl implements @Class@Repository {
  const @Class@RepositoryImpl(this.api);
  final @Class@Api api;
  @override
  Future<Result<List<@Class@Item>>> getItems() async {
    try {
      final items = await api.getItems().asApi();
      return Result.success(items.map((item) => item.toEntity()).toList());
    } on AppException catch (error) {
      return Result.failure(Failure.fromException(error));
    }
  }
}
''',
  'lib/application/@name@_providers.dart': '''
import 'package:@pkg@/core/network/dio_client.dart';
import 'package:@pkg@/features/@name@/data/@name@_api.dart';
import 'package:@pkg@/features/@name@/data/@name@_repository.dart';
import 'package:@pkg@/features/@name@/domain/repositories/@name@_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '@name@_providers.g.dart';

@riverpod
@Class@Repository @camel@Repository(Ref ref) => @Class@RepositoryImpl(@Class@Api(ref.watch(dioProvider)));
''',
  'lib/presentation/@name@_notifier.dart': r'''
import 'package:@pkg@/core/result/result.dart';
import 'package:@pkg@/features/@name@/application/@name@_providers.dart';
import 'package:@pkg@/features/@name@/domain/entities/@name@_item.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '@name@_notifier.g.dart';

// Retry is an explicit user action; do not hide failures behind background calls.
Duration? _noAutomaticRetry(int retryCount, Object error) => null;

@Riverpod(retry: _noAutomaticRetry)
class @Class@Notifier extends _$@Class@Notifier {
  @override
  Future<List<@Class@Item>> build() async {
    final result = await ref.watch(@camel@RepositoryProvider).getItems();
    switch (result) {
      case Success(:final data): return data;
      case FailureResult(:final failure):
        // AsyncValue carries the existing localized Failure contract.
        // ignore: only_throw_errors
        throw failure;
    }
  }
}
''',
  'lib/presentation/@name@_page.dart': '''
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:@pkg@/core/error/failure.dart';
import 'package:@pkg@/core/extensions/build_context_ext.dart';
import 'package:@pkg@/features/@name@/presentation/@name@_notifier.dart';
import 'package:@pkg@/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@RoutePage()
class @Class@Page extends ConsumerWidget {
  const @Class@Page({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t.@camel@.title)),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 960),
      child: ref.watch(@camel@Provider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(error is Failure ? context.failureMessage(error) : context.t.errors.unknown),
          FilledButton(onPressed: () => ref.invalidate(@camel@Provider), child: Text(context.t.common.retry)),
        ])),
        data: (items) => items.isEmpty ? Center(child: Text(context.t.common.empty)) :
          ListView.builder(itemCount: items.length, itemBuilder: (context, index) =>
            ListTile(key: ValueKey(items[index].id), title: Text(items[index].title))),
      ),
    )),
  );
}
''',
  'test/@name@_repository_test.dart': '''
import 'package:@pkg@/features/@name@/data/@name@_api.dart';
import 'package:@pkg@/features/@name@/data/@name@_repository.dart';
import 'package:@pkg@/features/@name@/data/models/@name@_dto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements @Class@Api {}
void main() {
  test('maps backend data and converts invalid responses to a failure', () async {
    final api = _Api();
    final repository = @Class@RepositoryImpl(api);
    when(api.getItems).thenAnswer((_) async => [const @Class@Dto(id: '1', title: 'First')]);
    final result = await repository.getItems();
    expect(result.data!.single.title, 'First');
    when(api.getItems).thenAnswer((_) async => throw const FormatException('Malformed response'));
    expect((await repository.getItems()).isFailure, isTrue);
  });
}
''',
  'test/@name@_page_test.dart': '''
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:@pkg@/core/error/failure.dart';
import 'package:@pkg@/core/error/failure_code.dart';
import 'package:@pkg@/core/result/result.dart';
import 'package:@pkg@/features/@name@/application/@name@_providers.dart';
import 'package:@pkg@/features/@name@/domain/entities/@name@_item.dart';
import 'package:@pkg@/features/@name@/domain/repositories/@name@_repository.dart';
import 'package:@pkg@/features/@name@/presentation/@name@_page.dart';
import 'package:@pkg@/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository implements @Class@Repository {
  int calls = 0;
  @override
  Future<Result<List<@Class@Item>>> getItems() async => ++calls == 1
    ? const Result.failure(Failure(code: FailureCode.network))
    : const Result.success([@Class@Item(id: '1', title: 'Recovered')]);
}
class _PendingRepository implements @Class@Repository {
  final response = Completer<Result<List<@Class@Item>>>();
  @override
  Future<Result<List<@Class@Item>>> getItems() => response.future;
}
void main() {
  testWidgets('page shows loading then an empty result without extra requests', (tester) async {
    await LocaleSettings.setLocale(AppLocale.en);
    final repository = _PendingRepository();
    await tester.pumpWidget(ProviderScope(overrides: [@camel@RepositoryProvider.overrideWithValue(repository)],
      child: TranslationProvider(child: const MaterialApp(home: @Class@Page()))));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.response.complete(const Result.success([]));
    await tester.pumpAndSettle();
    expect(find.text(t.common.empty), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Retry'), findsNothing);
  });
  testWidgets('page loads and retries through its repository', (tester) async {
    await LocaleSettings.setLocale(AppLocale.en);
    final repository = _Repository();
    await tester.pumpWidget(ProviderScope(overrides: [@camel@RepositoryProvider.overrideWithValue(repository)],
      child: TranslationProvider(child: const MaterialApp(home: @Class@Page()))));
    await tester.pumpAndSettle();
    expect(repository.calls, 1);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Recovered'), findsOneWidget);
    expect(repository.calls, 2);
  });
}
''',
};
const _dartKeywords = {
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
};
