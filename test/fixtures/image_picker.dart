import 'package:image_picker/image_picker.dart';

/// The plugin boundary only; preparation/recognition still use the real bridge.
class TestImagePicker extends ImagePicker {
  TestImagePicker({this.onPick, this.onRecover});
  final XFile? Function(ImageSource)? onPick;
  final Future<LostDataResponse> Function()? onRecover;
  final requests =
      <({ImageSource source, double? width, double? height, bool metadata})>[];
  int recoveries = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    requests.add((
      source: source,
      width: maxWidth,
      height: maxHeight,
      metadata: requestFullMetadata,
    ));
    return onPick == null
        ? XFile('/private/cache/plugin-photo.jpg')
        : onPick!(source);
  }

  @override
  Future<LostDataResponse> retrieveLostData() async {
    recoveries++;
    return onRecover == null ? LostDataResponse.empty() : onRecover!();
  }
}
