import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Full-screen looping, muted background video for the running screen. Used by
/// immersive (VTuber) themes that provide a [backgroundVideo] asset. While the
/// video loads (or if it fails) the [fallback] gradient shows through.
class VideoBackground extends StatefulWidget {
  const VideoBackground({
    super.key,
    required this.asset,
    required this.fallback,
  });

  final String asset;
  final Widget fallback;

  @override
  State<VideoBackground> createState() => _VideoBackgroundState();
}

class _VideoBackgroundState extends State<VideoBackground> {
  VideoPlayerController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final controller = VideoPlayerController.asset(
      widget.asset,
      // Even muted, the player claims audio focus by default: it would stop the
      // user's music, and every beep would take focus back and pause the video.
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // Keep showing the fallback if the asset is missing/undecodable.
    }
  }

  @override
  void didUpdateWidget(VideoBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) {
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _init();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_ready || controller == null) return widget.fallback;
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
