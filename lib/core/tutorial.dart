import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class TutorialPreview extends StatefulWidget {
  const TutorialPreview({super.key});

  @override
  State<TutorialPreview> createState() => _TutorialPreviewState();
}

class _TutorialPreviewState extends State<TutorialPreview> {
  VideoPlayerController? _video;
  bool _loading = false;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    final video = _video;
    if (!_visible && video != null && video.value.isPlaying) {
      unawaited(video.pause().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    final video = _video;
    if (video != null) unawaited(video.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading) return;
    var video = _video;
    if (video == null || video.value.hasError) {
      if (video != null) unawaited(video.dispose());
      video = VideoPlayerController.asset('assets/seruma-tutorial.mp4');
      setState(() {
        _video = video;
        _loading = true;
      });
      try {
        await video.initialize().timeout(const Duration(seconds: 15));
      } catch (_) {
        if (!mounted) return;
        unawaited(video.dispose());
        setState(() {
          _video = null;
          _loading = false;
        });
        _showError();
        return;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    }
    if (!_visible) return;
    try {
      if (video.value.isPlaying) {
        await video.pause();
      } else {
        if (video.value.isCompleted) await video.seekTo(Duration.zero);
        if (mounted && _visible) await video.play();
      }
    } catch (_) {
      if (mounted) _showError();
    }
  }

  void _showError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Video belum bisa diputar. Ketuk untuk coba lagi.'),
      ),
    );
  }

  Widget _frame(VideoPlayerController? video, VideoPlayerValue? value) {
    final ready = value?.isInitialized == true && value?.hasError != true;
    final playing = ready && value!.isPlaying;
    final label = playing
        ? 'Jeda video'
        : value?.isCompleted == true
        ? 'Putar ulang video'
        : 'Putar video tutorial';

    return Stack(
      fit: StackFit.expand,
      children: [
        if (ready)
          IgnorePointer(child: VideoPlayer(video!))
        else
          Image.asset(
            'assets/seruma-tutorial-preview.webp',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      semanticsLabel: 'Memuat video',
                    ),
                  )
                : Semantics(
                    button: true,
                    child: Tooltip(
                      message: label,
                      child: InkWell(
                        onTap: _toggle,
                        child: Align(
                          alignment: playing
                              ? Alignment.bottomLeft
                              : Alignment.center,
                          child: Padding(
                            padding: playing
                                ? const EdgeInsets.all(10)
                                : EdgeInsets.zero,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xd911304d),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xcaffffff),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(playing ? 5 : 12),
                                child: Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : value?.isCompleted == true
                                      ? Icons.replay_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: playing ? 21 : 29,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (ready)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(video!, allowScrubbing: true),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    final height = (MediaQuery.sizeOf(context).height * .30).clamp(
      200.0,
      252.0,
    );
    return Center(
      child: SizedBox(
        height: height,
        width: height * 9 / 16,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: const Color(0xff123959),
            border: Border.all(color: const Color(0x7affffff)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x52082846),
                blurRadius: 24,
                offset: Offset(0, 9),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(1),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: video == null
                  ? _frame(null, null)
                  : ValueListenableBuilder(
                      valueListenable: video,
                      builder: (context, value, _) => _frame(video, value),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
