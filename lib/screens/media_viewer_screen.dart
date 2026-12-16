import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/vault_item.dart';
import '../services/vault_service.dart';

class MediaViewerScreen extends StatefulWidget {
  final VaultItem item;
  final VaultService vaultService;

  const MediaViewerScreen({
    super.key,
    required this.item,
    required this.vaultService,
  });

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen> {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isMuted = false;
  bool _isProcessing = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.file(widget.item.file);
    _videoController = controller;

    await controller.initialize();
    controller.addListener(() {
      if (mounted) setState(() {});
    });
    if (!mounted) return;
    setState(() {
      _isVideoInitialized = true;
    });
    await controller.play();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _restoreToGallery() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    await _videoController?.pause();
    final success = await widget.vaultService.restoreToGallery(widget.item);

    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Restored to public Gallery.')),
      );
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to restore item. Please check storage permissions.'),
        ),
      );
    }
  }

  Future<void> _confirmAndDelete() async {
    if (_isProcessing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Permanently?'),
        content: const Text(
          'This will permanently delete the file from your vault. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    await _videoController?.pause();
    await widget.vaultService.deletePermanently(widget.item);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Permanently deleted from vault.')),
    );
    Navigator.of(context).pop(true);
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _showControls
          ? AppBar(
              backgroundColor: Colors.black87,
              title: Text(
                widget.item.originalName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16),
              ),
              actions: [
                IconButton(
                  tooltip: 'Restore to Gallery',
                  icon: const Icon(Icons.restore_rounded),
                  onPressed: _isProcessing ? null : _restoreToGallery,
                ),
                IconButton(
                  tooltip: 'Delete Permanently',
                  icon: const Icon(Icons.delete_forever_rounded),
                  onPressed: _isProcessing ? null : _confirmAndDelete,
                ),
              ],
            )
          : null,
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showControls = !_showControls),
            child: Center(
              child: widget.item.isVideo
                  ? _buildVideoPlayer()
                  : _buildImageViewer(),
            ),
          ),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      bottomNavigationBar: _showControls
          ? SafeArea(
              child: Container(
                color: Colors.black87,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.item.isVideo && _isVideoInitialized)
                      _buildVideoControls(),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessing ? null : _restoreToGallery,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Restore to Gallery'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  Theme.of(context).colorScheme.error,
                            ),
                            onPressed:
                                _isProcessing ? null : _confirmAndDelete,
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('Delete'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildImageViewer() {
    return InteractiveViewer(
      minScale: 0.8,
      maxScale: 5.0,
      child: Image.file(
        widget.item.file,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }

  Widget _buildVideoPlayer() {
    final controller = _videoController;
    if (!_isVideoInitialized || controller == null) {
      return const CircularProgressIndicator();
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
        if (_showControls)
          IconButton(
            iconSize: 64,
            color: Colors.white.withValues(alpha: 0.9),
            icon: Icon(
              controller.value.isPlaying
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_filled_rounded,
            ),
            onPressed: () {
              if (controller.value.isPlaying) {
                controller.pause();
              } else {
                controller.play();
              }
            },
          ),
      ],
    );
  }

  Widget _buildVideoControls() {
    final controller = _videoController!;
    final position = controller.value.position;
    final duration = controller.value.duration;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VideoProgressIndicator(
          controller,
          allowScrubbing: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          colors: VideoProgressColors(
            playedColor: Theme.of(context).colorScheme.primary,
            bufferedColor: Colors.white24,
            backgroundColor: Colors.white12,
          ),
        ),
        Row(
          children: [
            IconButton(
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
              onPressed: () {
                if (controller.value.isPlaying) {
                  controller.pause();
                } else {
                  controller.play();
                }
              },
            ),
            Text(
              '${_formatDuration(position)} / ${_formatDuration(duration)}',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const Spacer(),
            IconButton(
              icon: Icon(
                _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              ),
              onPressed: () {
                setState(() {
                  _isMuted = !_isMuted;
                  controller.setVolume(_isMuted ? 0.0 : 1.0);
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}
