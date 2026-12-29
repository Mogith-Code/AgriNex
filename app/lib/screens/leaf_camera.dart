import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';

/// The phone's camera for F47. [builder] draws the design over the picture.
class LiveCamera extends StatefulWidget {
  const LiveCamera({super.key, required this.onPhoto, required this.builder});

  /// Called with the picture bytes.
  final Future<void> Function(XFile photo) onPhoto;
  final Widget Function(BuildContext context, Widget view, CameraActions actions) builder;
  @override
  State<LiveCamera> createState() => _LiveCameraState();
}

class CameraActions {
  const CameraActions({required this.take, required this.flash, required this.flashOn, required this.busy, required this.ready});
  final VoidCallback? take, flash;
  final bool flashOn, busy, ready;
}

class _LiveCameraState extends State<LiveCamera> with WidgetsBindingObserver {
  CameraController? _camera;
  String? _problem;
  bool _flash = false, _busy = false;
  int _start = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  Future<void> _open() async {
    final no = ++_start;
    setState(() => _problem = null);
    CameraController? c;
    try {
      final all = await availableCameras();
      if (all.isEmpty) throw CameraException('none', null);
      final back = all.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull ?? all.first;
      c = CameraController(back, ResolutionPreset.veryHigh, enableAudio: false);
      await c.initialize();
      try {
        await c.setFlashMode(FlashMode.off);
      } on CameraException {
        // This camera has no flash.
      }
    } on CameraException catch (e) {
      await c?.dispose();
      if (!mounted || no != _start) return;
      final denied = e.code.contains('Denied') || e.code.contains('Restricted') || e.code.toLowerCase().contains('notallowed') || e.code == 'cameraPermission';
      setState(() => _problem = denied ? 'AgriNex cannot use the camera. Allow the camera in your phone settings, or choose a photo from the gallery.' : 'The camera did not start. You can choose a photo from the gallery.');
      return;
    }
    if (!mounted || no != _start) return c.dispose();
    setState(() {
      _camera = c;
      _flash = false;
    });
  }

  /// Other apps may need the camera, so let it go in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _start++;
      final c = _camera;
      setState(() => _camera = null);
      c?.dispose();
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _open();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _start++;
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    setState(() => _busy = true);
    try {
      await widget.onPhoto(await _camera!.takePicture());
    } on CameraException {
      if (mounted) toast(context, 'The photo was not taken. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFlash() async {
    try {
      await _camera!.setFlashMode(_flash ? FlashMode.off : FlashMode.torch);
      if (mounted) setState(() => _flash = !_flash);
    } on CameraException {
      if (mounted) toast(context, 'This phone has no flash for this camera.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _camera, ready = c != null && !_busy;
    final view = c != null
        // Fill the screen and cut the sides, never stretch the picture.
        ? ClipRect(child: OverflowBox(maxWidth: double.infinity, maxHeight: double.infinity, child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: MediaQuery.sizeOf(context).width, child: CameraPreview(c)))))
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: _problem == null ? const CircularProgressIndicator(color: C.lime) : Text(_problem!, style: T.body.c(C.white), textAlign: TextAlign.center),
            ),
          );
    return widget.builder(context, view, CameraActions(take: ready ? _take : null, flash: ready ? _toggleFlash : null, flashOn: _flash, busy: _busy, ready: c != null));
  }
}

/// True when this photo can be checked. Tells the farmer when it cannot.
Future<bool> usePhoto(BuildContext context, XFile file) async {
  final ok = await app.setPhoto(await file.readAsBytes());
  if (!ok && context.mounted) toast(context, 'This picture could not be opened. Please choose another one.');
  return ok;
}
