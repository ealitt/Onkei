import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state.dart';
import '../models.dart';

class SettingsDrawer extends StatelessWidget {
  const SettingsDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);

    return Drawer(
      width: 320,
      backgroundColor: theme.canvasColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("SETTINGS", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                   // GENERAL SECTION
                   _buildSectionHeader("GENERAL", theme),
                   SwitchListTile(
                     title: const Text("Show Source Badges", style: TextStyle(fontSize: 14)),
                     dense: true,
                     contentPadding: EdgeInsets.zero,
                     value: state.showSourceBadges,
                     onChanged: (val) => state.toggleSourceBadges(val),
                   ),
                   SwitchListTile(
                     title: const Text("Show Debug Logs", style: TextStyle(fontSize: 14)),
                     dense: true,
                     contentPadding: EdgeInsets.zero,
                     value: state.showDebugLogs,
                     onChanged: (val) => state.toggleDebugLogs(),
                   ),
                   const SizedBox(height: 16),
                                   
                  // Sleep Timer SECTION
                  _buildSectionHeader("SLEEP TIMER", theme),
                  DropdownButtonFormField<int>(
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: theme.cardColor,
                    ),
                    initialValue: 0, 
                    // This is simplified; ideally bind to actual timer value state if we persisted "selected minutes"
                    // But state has logic for it.
                    items: const [
                      DropdownMenuItem(value: 0, child: Text("Disabled")),
                      DropdownMenuItem(value: 15, child: Text("15 Minutes")),
                      DropdownMenuItem(value: 30, child: Text("30 Minutes")),
                      DropdownMenuItem(value: 60, child: Text("60 Minutes")),
                      DropdownMenuItem(value: 120, child: Text("2 Hours")),
                    ],
                    onChanged: (val) {
                      if (val != null) state.setSleepTimer(val);
                    },
                  ),
                  if (state.sleepTimerStatus.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        state.sleepTimerStatus, 
                        style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold)
                      ),
                    ),
                  const SizedBox(height: 24),

                  // THEMES SECTION
                  _buildSectionHeader("THEME", theme),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildThemeOption(context, 'earth', const Color(0xFF9D8B6C), "Earth"),
                      _buildThemeOption(context, 'moss', const Color(0xFF7A8F70), "Moss"),
                      _buildThemeOption(context, 'stone', const Color(0xFF8A8179), "Stone"),
                      _buildThemeOption(context, 'clay', const Color(0xFFA08876), "Clay"),
                      _buildThemeOption(context, 'mist', const Color(0xFF6B8CA3), "Mist"),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // DOWNLOADS SECTION
                  _buildSectionHeader("OFFLINE AUDIO", theme),
                  const Text(
                    "Download all tracks in a specific version:",
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDownloadAction(
                          context,
                          "Samples",
                          Icons.snippet_folder,
                          color: Colors.blue,
                          onTap: () => state.downloadAllSamples(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildDownloadAction(
                          context,
                          "1hr",
                          Icons.timer,
                          color: Colors.orange,
                          onTap: () => state.downloadAllOneHour(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildDownloadAction(
                          context,
                          "Full",
                          Icons.download_for_offline,
                          color: Colors.green,
                          onTap: () => state.downloadAllFull(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildDownloadAction(
                    context,
                    "Purge All Downloads",
                    Icons.delete_forever,
                    isDestructive: true,
                    onTap: () async {
                      for (var t in AudioData.allTracks) {
                        state.deleteDownload(t.id);
                      }
                    }
                  ),
                  
                  const SizedBox(height: 16),
                  const Text("Manage Individual Tracks:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  
                  // Track List for Downloads
                  ...AudioData.allTracks.where((t) => !t.isGenerated).map((track) {
                     final isDownloaded = state.isDownloaded(track.id);
                     final isSample = state.isSampleDownloaded(track.id);
                     final isOneHour = state.isOneHourDownloaded(track.id);
                     final isDownloading = state.isDownloading(track.id);
                     final hasAnyDownload = isDownloaded || isSample || isOneHour;

                     return InkWell(
                       onTap: () {
                         // Show download dialog
                         showDialog(
                           context: context,
                           builder: (ctx) => _DownloadDialogInSettings(track: track),
                         );
                       },
                       child: Container(
                         margin: const EdgeInsets.only(bottom: 8),
                         padding: const EdgeInsets.all(12),
                         decoration: BoxDecoration(
                           color: theme.cardColor,
                           borderRadius: BorderRadius.circular(8),
                           border: Border.all(color: Colors.black12),
                         ),
                         child: Row(
                           children: [
                             Expanded(
                               child: Column(
                                 crossAxisAlignment: CrossAxisAlignment.start,
                                 children: [
                                   Text(track.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                   if (hasAnyDownload)
                                     Row(
                                       children: [
                                         if (isSample)
                                           Container(
                                             margin: const EdgeInsets.only(right: 4, top: 4),
                                             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                             decoration: BoxDecoration(
                                               color: Colors.blue.withOpacity(0.2),
                                               borderRadius: BorderRadius.circular(4),
                                             ),
                                             child: const Text("Sample", style: TextStyle(fontSize: 9, color: Colors.blue)),
                                           ),
                                         if (isOneHour)
                                           Container(
                                             margin: const EdgeInsets.only(right: 4, top: 4),
                                             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                             decoration: BoxDecoration(
                                               color: Colors.orange.withOpacity(0.2),
                                               borderRadius: BorderRadius.circular(4),
                                             ),
                                             child: const Text("1hr", style: TextStyle(fontSize: 9, color: Colors.orange)),
                                           ),
                                         if (isDownloaded)
                                           Container(
                                             margin: const EdgeInsets.only(top: 4),
                                             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                             decoration: BoxDecoration(
                                               color: Colors.green.withOpacity(0.2),
                                               borderRadius: BorderRadius.circular(4),
                                             ),
                                             child: const Text("Full", style: TextStyle(fontSize: 9, color: Colors.green)),
                                           ),
                                       ],
                                     ),
                                 ],
                               ),
                             ),
                             if (isDownloading)
                               const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                             else
                               Icon(Icons.download, size: 20, color: theme.primaryColor),
                           ],
                         ),
                       ),
                     );
                  }).toList(),
                  
                   // Restore Hidden Tiles
                  if (state.hiddenTiles.isNotEmpty) ...[
                     const SizedBox(height: 24),
                     _buildSectionHeader("HIDDEN TILES", theme),
                     ...AudioData.allTracks.where((t) => state.hiddenTiles.contains(t.id)).map((track) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.black12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(track.title, style: const TextStyle(fontSize: 13)),
                              TextButton(
                                onPressed: () => state.restoreTile(track.id),
                                child: const Text("Restore", style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        );
                     }).toList(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
          color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
        ),
      ),
    );
  }

  Widget _buildThemeOption(BuildContext context, String key, Color color, String label) {
    final state = context.read<AppState>();
    final isSelected = state.currentTheme == key;
    
    return GestureDetector(
      onTap: () => state.setTheme(key),
      child: Container(
        width: 80,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.transparent, 
            width: 2
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 32, 
              height: 32, 
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
  
  Widget _buildDownloadAction(BuildContext context, String label, IconData icon, {bool isDestructive = false, Color? color, required VoidCallback onTap}) {
    final effectiveColor = isDestructive ? Colors.red : (color ?? Theme.of(context).primaryColor);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDestructive ? Colors.red.withOpacity(0.1) : (color?.withOpacity(0.1) ?? Theme.of(context).cardColor),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDestructive ? Colors.red.withOpacity(0.3) : (color?.withOpacity(0.3) ?? Colors.black12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: effectiveColor),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: effectiveColor,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadDialogInSettings extends StatelessWidget {
  final Track track;
  const _DownloadDialogInSettings({required this.track});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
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
