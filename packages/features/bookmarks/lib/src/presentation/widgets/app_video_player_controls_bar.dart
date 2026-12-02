import 'package:app_platform/app_platform.dart';
import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:localization/localization.dart';

class AppVideoPlayerControlsBar extends StatelessWidget {
  const AppVideoPlayerControlsBar({
    super.key,
    required this.controller,
    required this.rawController,
    required this.isFullscreen,
    required this.isMuted,
    required this.playbackSpeed,
    required this.onTogglePlay,
    required this.onToggleMute,
    required this.onSpeedSelected,
    required this.onFullscreenPressed,
  });

  final AppVideoPlayerController controller;
  final VideoPlayerController rawController;
  final bool isFullscreen;
  final bool isMuted;
  final double playbackSpeed;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onSpeedSelected;
  final VoidCallback onFullscreenPressed;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        top: false,
        bottom: isFullscreen,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _VideoProgressBar(rawController: rawController),
              _ControlsRow(
                controller: controller,
                isFullscreen: isFullscreen,
                isMuted: isMuted,
                playbackSpeed: playbackSpeed,
                onTogglePlay: onTogglePlay,
                onToggleMute: onToggleMute,
                onSpeedSelected: onSpeedSelected,
                onFullscreenPressed: onFullscreenPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoProgressBar extends StatelessWidget {
  const _VideoProgressBar({required this.rawController});

  final VideoPlayerController rawController;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: VideoProgressIndicator(
        rawController,
        allowScrubbing: true,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        colors: VideoProgressColors(
          playedColor: Theme.of(context).colorScheme.primary,
          bufferedColor: Theme.of(
            context,
          ).colorScheme.primaryContainer.withValues(alpha: 0.4),
          backgroundColor: context.semanticColors.onMediaBackdrop.withValues(
            alpha: 0.24,
          ),
        ),
      ),
    );
  }
}

class _ControlsRow extends StatelessWidget {
  const _ControlsRow({
    required this.controller,
    required this.isFullscreen,
    required this.isMuted,
    required this.playbackSpeed,
    required this.onTogglePlay,
    required this.onToggleMute,
    required this.onSpeedSelected,
    required this.onFullscreenPressed,
  });

  final AppVideoPlayerController controller;
  final bool isFullscreen;
  final bool isMuted;
  final double playbackSpeed;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onSpeedSelected;
  final VoidCallback onFullscreenPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final foregroundColor = context.semanticColors.onMediaBackdrop;
    return Row(
      children: [
        IconButton(
          icon: FaIcon(
            controller.value.isPlaying
                ? FontAwesomeIcons.pause
                : FontAwesomeIcons.play,
            color: foregroundColor,
          ),
          tooltip: controller.value.isPlaying
              ? l10n.videoPlayerPause
              : l10n.videoPlayerPlay,
          onPressed: onTogglePlay,
        ),
        IconButton(
          icon: FaIcon(
            isMuted
                ? FontAwesomeIcons.volumeXmark
                : controller.value.volume < 0.5
                ? FontAwesomeIcons.volumeLow
                : FontAwesomeIcons.volumeHigh,
            color: foregroundColor,
          ),
          tooltip: isMuted ? l10n.videoPlayerUnmute : l10n.videoPlayerMute,
          onPressed: onToggleMute,
        ),
        Expanded(
          child: Text(
            '${formatVideoDuration(controller.value.position)} / '
            '${formatVideoDuration(controller.value.duration)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: foregroundColor, fontSize: 13),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        _PlaybackSpeedMenu(
          playbackSpeed: playbackSpeed,
          onSelected: onSpeedSelected,
        ),
        const SizedBox(width: AppSpacing.sm),
        IconButton(
          icon: FaIcon(
            isFullscreen ? FontAwesomeIcons.compress : FontAwesomeIcons.expand,
            color: foregroundColor,
            size: 28,
          ),
          tooltip: isFullscreen
              ? l10n.videoPlayerExitFullScreen
              : l10n.videoPlayerFullScreen,
          onPressed: onFullscreenPressed,
        ),
      ],
    );
  }
}

class _PlaybackSpeedMenu extends StatelessWidget {
  const _PlaybackSpeedMenu({
    required this.playbackSpeed,
    required this.onSelected,
  });

  final double playbackSpeed;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<double>(
      initialValue: playbackSpeed,
      tooltip: context.l10n.videoPlayerPlaybackSpeed,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final speed in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
          PopupMenuItem(value: speed, child: Text('${speed}x')),
      ],
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Text(
          '${playbackSpeed}x',
          style: TextStyle(
            color: context.semanticColors.onMediaBackdrop,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

String formatVideoDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (duration.inHours > 0) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}
