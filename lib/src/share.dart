part of '../main.dart';

/// Lichess's share handoff, including the origin required by iPad share sheets.
Future<ShareResult> launchShareDialog(
  BuildContext context,
  ShareParams params,
) {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
  return SharePlus.instance.share(
    ShareParams(
      uri: params.uri,
      files: params.files,
      text: params.text,
      subject: params.subject,
      title: params.title,
      fileNameOverrides: params.fileNameOverrides,
      sharePositionOrigin: origin,
    ),
  );
}
