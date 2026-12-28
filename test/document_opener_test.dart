import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_filex/open_filex.dart';
import 'package:portal_cliente/services/document_opener.dart';

void main() {
  late Directory temp;
  late List<String> openedPaths;
  late ResultType answer;
  late DocumentOpener opener;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('document_opener_test');
    openedPaths = [];
    answer = ResultType.done;
    opener = DocumentOpener(
      getTempDirectory: () async => temp,
      openFile: (path, mimeType) async {
        openedPaths.add(path);
        return OpenResult(type: answer);
      },
    );
  });

  tearDown(() => temp.delete(recursive: true));

  Future<OpenDocumentResult> open(String fileName) => opener.open(
    fileName: fileName,
    mimeType: 'application/pdf',
    bytes: Uint8List.fromList([1, 2, 3]),
  );

  List<File> savedFiles() =>
      temp.listSync(recursive: true).whereType<File>().toList();

  test('guarda el archivo y lo abre', () async {
    expect(await open('factura.pdf'), OpenDocumentResult.opened);

    expect(openedPaths.single, endsWith('/invoice_documents/factura.pdf'));
    expect(File(openedPaths.single).readAsBytesSync(), [1, 2, 3]);
  });

  test('solo conserva el último documento y clear lo borra', () async {
    await open('una.pdf');
    await open('otra.pdf');
    expect(savedFiles().single.path, endsWith('otra.pdf'));

    await opener.clear();
    expect(savedFiles(), isEmpty);
  });

  test('un nombre con barras no sale de la carpeta', () async {
    await open('../../fuera');

    expect(openedPaths.single, endsWith('/invoice_documents/.._.._fuera.pdf'));
    expect(savedFiles(), hasLength(1));
  });

  test('sin el plugin instalado devuelve failed, no una excepción', () async {
    opener = DocumentOpener(
      getTempDirectory: () async => temp,
      openFile: (_, _) async => throw MissingPluginException(),
    );

    expect(await open('a.pdf'), OpenDocumentResult.failed);
  });

  test('distingue que no haya app de otros fallos', () async {
    answer = ResultType.noAppToOpen;
    expect(await open('a.pdf'), OpenDocumentResult.noApp);

    answer = ResultType.error;
    expect(await open('a.pdf'), OpenDocumentResult.failed);
  });
}
