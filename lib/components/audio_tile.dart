import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:hugeicons/hugeicons.dart';
import '../models.dart';
import '../state.dart';

class AudioTile extends StatelessWidget {
  final Track track;

  const AudioTile({super.key, required this.track});

  IconData _getIcon(List<String> tags) {
    if (tags.contains('ocean') || tags.contains('waves')) return Icons.tsunami;
    if (tags.contains('rain')) return Icons.water_drop;
    if (tags.contains('thunderstorm')) return Icons.flash_on;
    if (tags.contains('thunder') || tags.contains('storm')) return Icons.flash_on;
    if (tags.contains('fire') || tags.contains('campfire')) return Icons.local_fire_department;
    if (tags.contains('snow')) return Icons.ac_unit;
    if (tags.contains('wind') || tags.contains('air')) return Icons.air;
    if (tags.contains('cosmic') || tags.contains('space')) return Icons.rocket_launch;
    if (tags.contains('music')) return Icons.music_note;
    if (tags.contains('sleep') || tags.contains('bed')) return Icons.bed;
    if (tags.contains('meditation')) return Icons.self_improvement;
    if (tags.contains('waterfall')) return Icons.water;
    if (tags.contains('forest') || tags.contains('rainforest')) return Icons.forest;
    if (tags.contains('mountain')) return Icons.landscape;
    if (tags.contains('night')) return Icons.nightlight_round;
    if (tags.contains('white noise') || tags.contains('brown noise')) return Icons.graphic_eq;
    
    return Icons.headphones;
  }

  Color _getIconColor(List<String> tags, ThemeData theme, int? customColor) {
    if (customColor != null) return Color(customColor);
    
    if (tags.contains('ocean') || tags.contains('waves')) return const Color(0xFF4ea8de);
    if (tags.contains('rain')) return const Color(0xFF48cae4);
    if (tags.contains('thunder') || tags.contains('storm')) return const Color(0xFFffbe0b);
    if (tags.contains('fire') || tags.contains('campfire')) return const Color(0xFFf46752); // warm orange
    if (tags.contains('forest') || tags.contains('rainforest')) return const Color(0xFF90be6d);
    if (tags.contains('night')) return const Color(0xFF7209b7); // deep purple
    if (tags.contains('pink noise')) return const Color(0xFFff99cc); // pink
    if (tags.contains('white noise') || tags.contains('fan')) return const Color(0xFFAAAAAA);
    if (tags.contains('brown noise')) return const Color(0xFF8D6E63);
    
    return theme.primaryColor;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isPlaying = state.isPlaying(track.id);
    final isDownloading = state.isDownloading(track.id);
    final downloadProgress = state.getDownloadProgress(track.id);
    final hasFull = state.isDownloaded(track.id);
    final hasSample = state.isSampleDownloaded(track.id);
    final hasOneHour = state.isOneHourDownloaded(track.id);
    final isLoading = state.isLoading(track.id);
    final theme = Theme.of(context);

    // Build the tile content
    Widget tileContent = Opacity(
      opacity: isLoading ? 0.5 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: isPlaying ? theme.highlightColor : theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPlaying ? theme.primaryColor : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      child: Stack(
        children: [
          // Main Content
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                if (isDownloading && !track.isGenerated)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                           SizedBox(
                             height: 40, width: 40,
                             child: CircularProgressIndicator(value: downloadProgress, color: theme.primaryColor),
                           ),
                           const SizedBox(height: 8),
                           Text(
                             '${(downloadProgress * 100).toInt()}%', 
                             style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)
                           ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  // Animated Icon
                  Animate(
                    target: isPlaying ? 1 : 0,
                    effects: [
                      ScaleEffect(begin: const Offset(1,1), end: const Offset(1.1, 1.1), duration: 600.ms, curve: Curves.easeInOut),
                    ],
                    onPlay: (controller) => controller.repeat(reverse: true),
                    child: _buildIcon(track, isPlaying, theme),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    track.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isPlaying ? Colors.white : theme.textTheme.bodyMedium?.color,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ),

          // Source Badge
          if (state.showSourceBadges)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  track.isGenerated
                      ? "GENERATED"
                      : (hasFull ? "FULL" : (hasOneHour ? "1HR" : (hasSample ? "SAMPLE" : "STREAM"))),
                  style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                ),
              ),
            ),

          // Download Status Markers
          if (!track.isGenerated && (hasFull || hasOneHour || hasSample))
            Positioned(
              top: 8,
              right: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasSample)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: const BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (hasOneHour)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: const BoxDecoration(
                        color: Colors.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (hasFull)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),

          // Hide Button (Edit Mode)
          if (state.editMode)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.red, size: 20),
                onPressed: () => state.hideTile(track.id),
              ),
            ),

          // Volume Slider (Playing Mode)
          if (isPlaying && !state.editMode)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.2),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    const Icon(Icons.volume_down, size: 12, color: Colors.white70),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          trackHeight: 2,
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: state.getVolume(track.id),
                          onChanged: (v) => state.setVolume(track.id, v),
                          activeColor: Colors.white,
                          inactiveColor: Colors.white30,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Loading Spinner (while loading audio to play)
          if (isLoading && !isDownloading)
             const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      ),
    );



    // Add wiggle animation in edit mode (like iOS app rearrangement)
    Widget animatedTile = state.editMode
        ? Animate(
            autoPlay: true,
            onPlay: (controller) => controller.repeat(reverse: true),
            effects: [
              // Subtle rotation wiggle
              RotateEffect(
                begin: -0.01,
                end: 0.01,
                duration: 150.ms,
                curve: Curves.easeInOut,
              ),
              // Very subtle scale pulse
              ScaleEffect(
                begin: const Offset(1.0, 1.0),
                end: const Offset(0.98, 0.98),
                duration: 300.ms,
                curve: Curves.easeInOut,
              ),
            ],
            child: tileContent,
          )
        : tileContent;

    return InkWell(
      onTap: () {
        if (state.editMode) {
          // Open Edit Dialog
          showDialog(
            context: context,
            builder: (ctx) => _EditTrackDialog(track: track)
          );
          return;
        }
        state.togglePlayback(track.id);
      },
      // Don't handle long-press in edit mode - let ReorderableBuilder handle it for drag
      onLongPress: state.editMode ? null : () {
        // Show download dialog for non-generated tracks
        if (!track.isGenerated && track.url.isNotEmpty) {
          showDialog(
            context: context,
            builder: (ctx) => _DownloadDialog(track: track),
          );
        } else {
          state.toggleEditMode();
        }
      },
      onDoubleTap: () {
        if (!state.editMode) state.forceRestart(track.id);
      },
      borderRadius: BorderRadius.circular(16),
      child: animatedTile,
    );
  }
  Widget _buildIcon(Track track, bool isPlaying, ThemeData theme) {
    Color color = isPlaying ? Colors.white : _getIconColor(track.tags, theme, track.customColor);
    
    if (track.customIconCode != null) {
      if (track.customIconCode! < 0) {
        // It's a HugeIcon (mapped by index)
        final index = (track.customIconCode! * -1) - 1;
        if (index >= 0 && index < _hugeIconsList.length) {
          return Stack(
            alignment: Alignment.center,
            children: [
              // Dark stroke
              HugeIcon(
                icon: _hugeIconsList[index], 
                color: const Color(0xFF2C2C2C),
                size: 42.0,
              ),
              // Main icon
              HugeIcon(
                icon: _hugeIconsList[index], 
                color: color,
                size: 40.0,
              ),
            ],
          );
        }
      } else {
        // Material Icon
         return Icon(
           IconData(track.customIconCode!, fontFamily: 'MaterialIcons'),
           size: 40,
           color: color,
         );
      }
    }
    
    // Default
    return Icon(
      _getIcon(track.tags),
      size: 40,
      color: color,
    );
  }
} // End of AudioTile class

// Global list for mapping - Nature Sounds Icons
final List<dynamic> _hugeIconsList = [
  HugeIcons.strokeRoundedRain,
  HugeIcons.strokeRoundedCloud,
  HugeIcons.strokeRoundedFire,
  HugeIcons.strokeRoundedLeaf01,
  HugeIcons.strokeRoundedSun03,
  HugeIcons.strokeRoundedMoon02,
  HugeIcons.strokeRoundedStar,
  HugeIcons.strokeRoundedYoga01,
  HugeIcons.strokeRoundedMusicNote01,
  HugeIcons.strokeRoundedHeadphones,
  HugeIcons.strokeRoundedPlay,
  HugeIcons.strokeRoundedPause,
  HugeIcons.strokeRoundedClock01,
  HugeIcons.strokeRoundedAlarmClock,
  HugeIcons.strokeRoundedFavourite,
  HugeIcons.strokeRoundedFlash,
  HugeIcons.strokeRoundedTree01,
  HugeIcons.strokeRoundedHome01,
  HugeIcons.strokeRoundedCoffee01,
  HugeIcons.strokeRoundedBookOpen01,
  HugeIcons.strokeRoundedSmartPhone01,
  HugeIcons.strokeRoundedWifi01,
  HugeIcons.strokeRoundedBluetooth,
  HugeIcons.strokeRoundedBatteryFull,
  HugeIcons.strokeRoundedCalendar01,
  HugeIcons.strokeRoundedCamera01,
  HugeIcons.strokeRoundedImage01,
  HugeIcons.strokeRoundedVideo01,
  HugeIcons.strokeRoundedMic01,
  HugeIcons.strokeRoundedStop,
  HugeIcons.strokeRoundedArrowRight01,
  HugeIcons.strokeRoundedArrowLeft01,
  HugeIcons.strokeRoundedRepeat,
  HugeIcons.strokeRoundedShuffle,
  HugeIcons.strokeRoundedThumbsUp,
  HugeIcons.strokeRoundedBubbleChat,
  HugeIcons.strokeRoundedMail01,
  HugeIcons.strokeRoundedLocation01,
  HugeIcons.strokeRoundedCompass,
  HugeIcons.strokeRoundedNavigation01,
  HugeIcons.strokeRoundedFlag01,
  HugeIcons.strokeRoundedGift,
  HugeIcons.strokeRoundedShoppingBag01,
  HugeIcons.strokeRoundedCreditCard,
  HugeIcons.strokeRoundedWallet01,
  HugeIcons.strokeRoundedIdea01,
  HugeIcons.strokeRoundedKey01,
  HugeIcons.strokeRoundedLock,
  HugeIcons.strokeRoundedEye,
  HugeIcons.strokeRoundedGlobe02,
  HugeIcons.strokeRoundedBriefcase01,
  HugeIcons.strokeRoundedBus01,
  HugeIcons.strokeRoundedCar01,
  HugeIcons.strokeRoundedPlane,
  HugeIcons.strokeRoundedRocket,
  HugeIcons.strokeRoundedSent,
];


class _EditTrackDialog extends StatefulWidget {
  final Track track;
  const _EditTrackDialog({required this.track});

  @override
  State<_EditTrackDialog> createState() => _EditTrackDialogState();
}

class _EditTrackDialogState extends State<_EditTrackDialog> {
  late TextEditingController _titleController;
  Color? _selectedColor;
  int? _selectedIconCode; // Stores the int code directly

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.track.title);
    if (widget.track.customColor != null) {
      _selectedColor = Color(widget.track.customColor!);
    }
    if (widget.track.customIconCode != null) {
       _selectedIconCode = widget.track.customIconCode;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    
    return AlertDialog(
      title: const Text("Edit Track"),
      content: SingleChildScrollView(
        child: Column(
          children: [
             TextField(
               controller: _titleController,
               decoration: const InputDecoration(labelText: "Title"),
             ),
             const SizedBox(height: 16),
             const Text("Icon Color:"),
             const SizedBox(height: 8),
              // Colors
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                   // Pastel/Calm Palette - Hue Ordered
                  _colorOption(const Color(0xFFFF9AA2)), // Salmon Pink
                  _colorOption(const Color(0xFFFFB7B2)), // Light Pink
                  _colorOption(const Color(0xFFFFDAC1)), // Peach
                  _colorOption(const Color(0xFFFFE0B2)), // Apricot
                  _colorOption(const Color(0xFFFFE4C4)), // Bisque
                  _colorOption(const Color(0xFFFFF2CC)), // Pale Yellow
                  _colorOption(const Color(0xFFF9F871)), // Lemon
                  _colorOption(const Color(0xFFE2F0CB)), // Tea Green
                  _colorOption(const Color(0xFFB5EAD7)), // Mint
                  _colorOption(const Color(0xFF98FF98)), // Mint Green
                  _colorOption(const Color(0xFFE0F7FA)), // Cyan Mist
                  _colorOption(const Color(0xFF90DBF4)), // Light Sky
                  _colorOption(const Color(0xFFA0C4FF)), // Cornflower
                  _colorOption(const Color(0xFFB9D7EA)), // Steel Blue
                  _colorOption(const Color(0xFFB0C4DE)), // Light Steel
                  _colorOption(const Color(0xFFE6E6FA)), // Lavender
                  _colorOption(const Color(0xFFD7BDE2)), // Plum
                  _colorOption(const Color(0xFFC7CEEA)), // Periwinkle
                  _colorOption(const Color(0xFFF08080)), // Light Coral
                  _colorOption(const Color(0xFFD8BFD8)), // Thistle
                  _colorOption(const Color(0xFF95A9A0)), // Sage/Gray
                  _colorOption(const Color(0xFF8A8179)), // Stone
                  _colorOption(const Color(0xFFC0C0C0)), // Silver
                ],
              ),
              
              const SizedBox(height: 16),
              const Text("Icon (Tap to select):"),
              const SizedBox(height: 8),
              
              // Scrollable Icon Grid
              Container(
                height: 200, // Fixed height for scrolling
                width: double.maxFinite,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                   child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                       // Minimal & Huge Icons Mixed
                       
                       // HugeIcons (Negative codes)
                       ...List.generate(_hugeIconsList.length, (index) {
                          // Code is -(index + 1)
                          return _hugeIconOption(_hugeIconsList[index], -(index + 1));
                       }),
                    ],
                  ),
                ),
              ),

          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        TextButton(
          onPressed: () {
            state.updateTrack(
              widget.track.id,
              title: _titleController.text,
              iconCode: _selectedIconCode,
              color: _selectedColor?.value,
            );
            Navigator.pop(context);
          }, 
          child: const Text("Save")
        ),
      ],
    );
  }
  
  Widget _colorOption(Color color) {
    final isSelected = _selectedColor?.value == color.value;
    return GestureDetector(
      onTap: () => setState(() => _selectedColor = color),
      child: Container(
        width: 30, height: 30,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: isSelected ? Border.all(color: Colors.black, width: 2) : null,
        ),
      ),
    );
  }
  
  Widget _hugeIconOption(dynamic icon, int code) {
     final isSelected = _selectedIconCode == code;
     final displayColor = isSelected ? (_selectedColor ?? Colors.blue) : Colors.grey;
     
     return GestureDetector(
       onTap: () => setState(() => _selectedIconCode = code),
       child: Container(
         width: 44, height: 44, // Slightly larger touch area
         decoration: BoxDecoration(
           color: const Color(0xFF2C2C2C), // Dark tint background for contrast against light dialog
           shape: BoxShape.circle,
           border: Border.all(
             color: isSelected ? displayColor : Colors.transparent, 
             width: 2
           ),
           boxShadow: [
             if (isSelected) 
               BoxShadow(color: displayColor.withOpacity(0.4), blurRadius: 8, spreadRadius: 1)
           ]
         ),
         alignment: Alignment.center,
         child: HugeIcon(
           icon: icon, 
           color: displayColor,
           size: 24,
         ),
       ),
     );
  }
}

class _DownloadDialog extends StatelessWidget {
  final Track track;
  const _DownloadDialog({required this.track});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final hasSample = state.isSampleDownloaded(track.id);
    final hasOneHour = state.isOneHourDownloaded(track.id);
    final hasFull = state.isDownloaded(track.id);

    return AlertDialog(
      title: Text("Download ${track.title}"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Select version to download:", style: TextStyle(fontSize: 14)),
          const SizedBox(height: 12),
          const Text(
            "Note: Downloading a new version will delete any previously downloaded version.",
            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          _downloadButton(
            context,
            state,
            "Sample (~5MB)",
            "Quick preview - first 5 minutes",
            hasSample,
            Colors.blue,
            () {
              state.downloadTrack(track.id, version: 'sample');
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
          _downloadButton(
            context,
            state,
            "1 Hour (~60MB)",
            "Medium length for shorter sessions",
            hasOneHour,
            Colors.orange,
            () {
              state.downloadTrack(track.id, version: '1hr');
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
          _downloadButton(
            context,
            state,
            "Full Length",
            "Complete audio file (${track.duration})",
            hasFull,
            Colors.green,
            () {
              state.downloadTrack(track.id, version: 'full');
              Navigator.pop(context);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
      ],
    );
  }

  Widget _downloadButton(
    BuildContext context,
    AppState state,
    String title,
    String description,
    bool isDownloaded,
    Color color,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isDownloaded ? color.withOpacity(0.3) : color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        onPressed: onPressed,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
                if (isDownloaded)
                  const Icon(Icons.check_circle, size: 16),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}
