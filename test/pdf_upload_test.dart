import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/providers/upload_provider.dart';
import 'package:portal_cliente/repositories/auth_repository.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/repositories/profile_repository.dart';
import 'package:portal_cliente/screens/documents_list_screen.dart';
import 'package:portal_cliente/utils/upload_validation.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends Fake implements AuthRepository {}

class _FakeProfileRepository extends Fake implements ProfileRepository {}

class _EmptyInvoiceRepository extends Fake implements InvoiceRepository {
  @override
  Future<InvoicePage> getInvoices({
    InvoiceFilter tipo = InvoiceFilter.todas,
    String search = '',
    int page = 1,
    int pageSize = 20,
    String? dateFrom,
    String? dateTo,
  }) async => const InvoicePage(items: [], page: 1, pageSize: 20, total: 0);
}

/// Apunta qué se ha pedido subir, sin subir nada.
class _RecordingUploadProvider extends UploadProvider {
  _RecordingUploadProvider() : super(_EmptyInvoiceRepository());

  final List<(String, Uint8List)> uploads = [];

  @override
  Future<void> upload({
    required String fileName,
    required Uint8List bytes,
  }) async => uploads.add((fileName, bytes));
}

/// Archivo en memoria que dice pesar [size] y apunta si alguien lo lee.
class _FakeXFile extends Fake implements XFile {
  _FakeXFile(this.name, this.size);

  @override
  final String name;
  final int size;
  bool wasRead = false;

  @override
  Future<int> length() async => size;

  @override
  Future<Uint8List> readAsBytes() async {
    wasRead = true;
    return Uint8List.fromList([1, 2, 3]);
  }
}

final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(this.xFile);

  @override
  final XFile xFile;

  @override
  String get name => xFile.name;
  @override
  Uri get uri => Uri.file('/cache/$name');
  @override
  int? lengthSync() => null;
  @override
  Future<int?> length() => xFile.length();
  @override
  Future<Uint8List> readAsBytes() => xFile.readAsBytes();
  @override
  Stream<Uint8List> readAsByteStream() => throw UnimplementedError();
}

class _FakeFilePicker extends FilePickerPlatform {
  Future<PlatformFile?> Function() answer = () async => null;
  List<String>? requestedExtensions;
  int clears = 0;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    requestedExtensions = allowedExtensions;
    return answer();
  }

  @override
  Future<bool?> clearTemporaryFiles() async {
    clears++;
    return true;
  }
}

void main() {
  late _FakeFilePicker picker;
  late _RecordingUploadProvider uploads;

  setUp(() {
    picker = _FakeFilePicker();
    FilePickerPlatform.instance = picker;
    uploads = _RecordingUploadProvider();
  });

  Future<void> choosePdf(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => InvoicesProvider(_EmptyInvoiceRepository()),
          ),
          ChangeNotifierProvider<UploadProvider>.value(value: uploads),
          ChangeNotifierProvider(
            create: (_) => SessionProvider(
              _FakeAuthRepository(),
              _FakeProfileRepository(),
            ),
          ),
        ],
        child: const MaterialApp(home: DocumentsListScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir un PDF'));
    await tester.pumpAndSettle();
  }

  testWidgets('sube el PDF elegido y borra la copia temporal', (tester) async {
    final file = _FakeXFile('luz.pdf', 3);
    picker.answer = () async => _FakePlatformFile(file);
    await choosePdf(tester);

    expect(picker.requestedExtensions, ['pdf']);
    expect(uploads.uploads.single.$1, 'luz.pdf');
    expect(uploads.uploads.single.$2, [1, 2, 3]);
    expect(picker.clears, 1);
  });

  testWidgets('un PDF demasiado grande se rechaza sin leerlo', (tester) async {
    final file = _FakeXFile('enorme.pdf', maxUploadBytes + 1);
    picker.answer = () async => _FakePlatformFile(file);
    await choosePdf(tester);

    expect(find.text('El archivo supera los 10 MB'), findsOneWidget);
    expect(file.wasRead, isFalse);
    expect(uploads.uploads, isEmpty);
    expect(picker.clears, 1);
  });

  testWidgets('cancelar no sube nada ni muestra error', (tester) async {
    await choosePdf(tester);

    expect(uploads.uploads, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('si el selector falla, avisa', (tester) async {
    picker.answer = () async => throw Exception('sin selector');
    await choosePdf(tester);

    expect(find.text('No se ha podido abrir el PDF'), findsOneWidget);
    expect(uploads.uploads, isEmpty);
  });
}
