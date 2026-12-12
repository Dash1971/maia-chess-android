import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart'
    show SharePlatform;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';
import 'package:wakelock_plus/wakelock_plus.dart'
    show wakelockPlusPlatformInstance;

// Test doubles for the plugins' public interfaces, without a custom native channel.
Future<dynamic> Function(MethodCall) _actions = (_) async => null;
final _share = _TestShare();
void installPlatformActions(Future<dynamic> Function(MethodCall) actions) {
  _actions = actions;
  FilePickerPlatform.instance = _TestPicker();
  SharePlatform.instance = _share;
  UrlLauncherPlatform.instance = _TestUrls();
  WakelockPlusPlatformInterface.instance = _TestWakelock();
  wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance;
}

final class TestPickedFile extends PlatformFile {
  TestPickedFile(this.bytes);
  final Uint8List bytes;
  @override
  String get name => 'test.pgn';
  @override
  Uri get uri => Uri.dataFromBytes(bytes);
  @override
  XFile get xFile => XFile.fromData(bytes, name: name);
  @override
  int lengthSync() => bytes.length;
  @override
  Future<int> length() async => bytes.length;
  @override
  Future<Uint8List> readAsBytes() async => bytes;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

class _TestPicker extends FilePickerPlatform {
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
  }) async {
    final result = await _actions(const MethodCall('pickFile'));
    return result == null
        ? null
        : TestPickedFile(
            result is String
                ? Uint8List.fromList(utf8.encode(result))
                : result as Uint8List,
          );
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final result = await _actions(
      MethodCall('saveFile', {
        'pgn': utf8.decode(bytes),
        'bytes': bytes,
        'fileName': fileName,
        'mimeType': mimeType,
      }),
    );
    return result == true ? Uri.file('/saved/$fileName') : null;
  }

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final content = BytesBuilder(copy: false);
    await for (final chunk in data) {
      content.add(chunk);
    }
    final bytes = content.takeBytes();
    final result = await _actions(
      MethodCall('saveFileFromStream', {
        'bytes': bytes,
        'fileName': fileName,
        'mimeType': mimeType,
      }),
    );
    return result == true ? Uri.file('/saved/$fileName') : null;
  }
}

class _TestShare extends SharePlatform {
  @override
  Future<ShareResult> share(ShareParams params) async {
    final files = params.files ?? const <XFile>[];
    final contents = [for (final file in files) await file.readAsBytes()];
    final bytes = contents.isEmpty ? null : contents.first;
    await _actions(
      MethodCall('share', {
        'pgn': bytes == null ? null : utf8.decode(bytes),
        'bytes': bytes,
        'pgns': [for (final content in contents) utf8.decode(content)],
        'names': [for (final file in files) file.name],
        'fen': params.text,
        'shareTitle': params.title,
        'params': params,
      }),
    );
    return const ShareResult('test', ShareResultStatus.success);
  }
}

class _TestUrls extends UrlLauncherPlatform {
  @override
  get linkDelegate => null;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async =>
      await _actions(MethodCall('launchUrl', {'url': url})) != false;
}

class _TestWakelock extends WakelockPlusPlatformInterface {
  @override
  Future<void> toggle({required bool enable}) async {
    await _actions(MethodCall('toggle', {'enabled': enable}));
  }
}
