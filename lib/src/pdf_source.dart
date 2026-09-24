import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdfrx/pdfrx.dart';

/// Defines the source type for loading a PDF document.
enum PdfSourceType {
  /// Remote PDF URL loaded over HTTP/HTTPS.
  network,

  /// In-memory binary data ([Uint8List]).
  data,

  /// Local Flutter asset bundle path.
  asset,

  /// Local file system path.
  file,
}

/// Represents a source for loading a PDF document.
///
/// Supports loading from:
/// - Remote URLs: [PdfSource.network]
/// - Raw Byte Data: [PdfSource.data]
/// - Flutter Assets: [PdfSource.asset]
/// - Local File system: [PdfSource.file]
abstract class PdfSource {
  const PdfSource._();

  /// The type of this source.
  PdfSourceType get type;

  /// Creates a [PdfSource] that loads a PDF from a remote HTTP/HTTPS [url].
  ///
  /// Optional [headers] can be provided for authorization or custom requests.
  /// [timeout] defaults to 30 seconds.
  const factory PdfSource.network(
    String url, {
    Map<String, String>? headers,
    Duration? timeout,
  }) = _NetworkPdfSource;

  /// Creates a [PdfSource] from in-memory byte data ([data]).
  ///
  /// Optional [sourceName] can be used for debugging/identification.
  const factory PdfSource.data(
    Uint8List data, {
    String? sourceName,
  }) = _DataPdfSource;

  /// Creates a [PdfSource] from a Flutter asset path.
  const factory PdfSource.asset(
    String assetPath,
  ) = _AssetPdfSource;

  /// Creates a [PdfSource] from a local file path.
  const factory PdfSource.file(
    String filePath,
  ) = _FilePdfSource;

  /// Asynchronously resolves and loads the [PdfDocument] for this source.
  Future<PdfDocument> loadDocument({
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
  });

  /// Asynchronously fetches raw bytes if needed for export or offline caching.
  Future<Uint8List> getBytes();
}

class _NetworkPdfSource extends PdfSource {
  const _NetworkPdfSource(
    this.url, {
    this.headers,
    this.timeout,
  }) : super._();

  final String url;
  final Map<String, String>? headers;
  final Duration? timeout;

  @override
  PdfSourceType get type => PdfSourceType.network;

  @override
  Future<Uint8List> getBytes() async {
    final reqHeaders = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Accept': 'application/pdf,*/*',
      ...?headers,
    };

    final response = await http
        .get(Uri.parse(url), headers: reqHeaders)
        .timeout(timeout ?? const Duration(minutes: 5));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    } else {
      throw HttpException(
        'Failed to download PDF from $url (HTTP ${response.statusCode}: ${response.reasonPhrase})',
      );
    }
  }

  @override
  Future<PdfDocument> loadDocument({
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
  }) async {
    pdfrxFlutterInitialize();
    final reqHeaders = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Accept': 'application/pdf,*/*',
      ...?headers,
    };

    try {
      return await PdfDocument.openUri(
        Uri.parse(url),
        headers: reqHeaders,
        preferRangeAccess: true,
        useProgressiveLoading: true,
        passwordProvider: passwordProvider,
        firstAttemptByEmptyPassword: firstAttemptByEmptyPassword,
      );
    } catch (e) {
      // Fallback to downloading bytes directly if openUri is not supported on current platform/scheme
      final bytes = await getBytes();
      return await PdfDocument.openData(
        bytes,
        sourceName: url,
        passwordProvider: passwordProvider,
        firstAttemptByEmptyPassword: firstAttemptByEmptyPassword,
      );
    }
  }


  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _NetworkPdfSource &&
          runtimeType == other.runtimeType &&
          url == other.url;

  @override
  int get hashCode => url.hashCode;
}

class _DataPdfSource extends PdfSource {
  const _DataPdfSource(
    this.data, {
    this.sourceName,
  }) : super._();

  final Uint8List data;
  final String? sourceName;

  @override
  PdfSourceType get type => PdfSourceType.data;

  @override
  Future<Uint8List> getBytes() async => data;

  @override
  Future<PdfDocument> loadDocument({
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
  }) async {
    pdfrxFlutterInitialize();
    return await PdfDocument.openData(
      data,
      sourceName: sourceName ?? 'memory_data_${data.lengthInBytes}',
      passwordProvider: passwordProvider,
      firstAttemptByEmptyPassword: firstAttemptByEmptyPassword,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _DataPdfSource &&
          runtimeType == other.runtimeType &&
          data == other.data;

  @override
  int get hashCode => data.hashCode;
}

class _AssetPdfSource extends PdfSource {
  const _AssetPdfSource(this.assetPath) : super._();

  final String assetPath;

  @override
  PdfSourceType get type => PdfSourceType.asset;

  @override
  Future<Uint8List> getBytes() async {
    final byteData = await rootBundle.load(assetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  @override
  Future<PdfDocument> loadDocument({
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
  }) async {
    pdfrxFlutterInitialize();
    return await PdfDocument.openAsset(
      assetPath,
      passwordProvider: passwordProvider,
      firstAttemptByEmptyPassword: firstAttemptByEmptyPassword,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _AssetPdfSource &&
          runtimeType == other.runtimeType &&
          assetPath == other.assetPath;

  @override
  int get hashCode => assetPath.hashCode;
}

class _FilePdfSource extends PdfSource {
  const _FilePdfSource(this.filePath) : super._();

  final String filePath;

  @override
  PdfSourceType get type => PdfSourceType.file;

  @override
  Future<Uint8List> getBytes() async {
    final file = File(filePath);
    return await file.readAsBytes();
  }

  @override
  Future<PdfDocument> loadDocument({
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
  }) async {
    pdfrxFlutterInitialize();
    return await PdfDocument.openFile(
      filePath,
      passwordProvider: passwordProvider,
      firstAttemptByEmptyPassword: firstAttemptByEmptyPassword,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _FilePdfSource &&
          runtimeType == other.runtimeType &&
          filePath == other.filePath;

  @override
  int get hashCode => filePath.hashCode;
}
