import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class TutorialButton extends StatelessWidget {
  const TutorialButton({super.key});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => const _TutorialDialog(),
    ),
    icon: const Icon(Icons.play_circle_outline_rounded, size: 24),
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: const Color(0x220a3152),
      side: const BorderSide(color: Color(0x88ffffff)),
      minimumSize: const Size(0, 52),
    ),
    label: const Text('Tonton tutorial · 25 detik'),
  );
}

class _TutorialDialog extends StatefulWidget {
  const _TutorialDialog();

  @override
  State<_TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<_TutorialDialog> {
  late final VideoPlayerController _video = VideoPlayerController.asset(
    'assets/seruma-tutorial.mp4',
  );
  late final Future<void> _ready = _video.initialize().timeout(
    const Duration(seconds: 15),
  );

  @override
  void initState() {
    super.initState();
    // Start loading after the user opens the tutorial.
    _ready.ignore();
  }

  @override
  void dispose() {
    unawaited(_video.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_video.value.isPlaying) {
        await _video.pause();
      } else {
        if (_video.value.isCompleted) await _video.seekTo(Duration.zero);
        await _video.play();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video gagal diputar. Coba lagi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        width: 312,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tutorial Seruma',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup tutorial',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Flexible(
              child: FutureBuilder<void>(
                future: _ready,
                builder: (context, loading) {
                  if (loading.hasError) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Video belum bisa dibuka. Tutup dan coba lagi.',
                      ),
                    );
                  }
                  if (loading.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Memuat tutorial',
                      ),
                    );
                  }
                  return ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: _video,
                    builder: (context, value, _) {
                      if (value.hasError) {
                        return const Text(
                          'Video gagal diputar. Tutup dan coba lagi.',
                        );
                      }
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Flexible(
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: value.aspectRatio,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: VideoPlayer(_video),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          VideoProgressIndicator(_video, allowScrubbing: true),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: _toggle,
                            icon: Icon(
                              value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(
                              value.isPlaying
                                  ? 'Jeda video'
                                  : value.isCompleted
                                  ? 'Putar ulang'
                                  : 'Putar video',
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
