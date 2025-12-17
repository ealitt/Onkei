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
                    value: 0, 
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
                  _buildDownloadAction(
                    context, 
                    "Download All Tracks", 
                    Icons.download_for_offline, 
                    onTap: () async {
                      // Trigger all downloads
                      for (var t in AudioData.allTracks) {
                        if (t.isGenerated) continue;
                        if (!state.isDownloaded(t.id)) {
                           // don't await sequentially, let them queue or parallel
                           state.downloadTrack(t.id);
                        }
                      }
                    }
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
                     final isDownloading = state.isDownloading(track.id);
                     
                     return Container(
                       margin: const EdgeInsets.only(bottom: 8),
                       padding: const EdgeInsets.all(8),
                       decoration: BoxDecoration(
                         color: theme.cardColor,
                         borderRadius: BorderRadius.circular(8),
                         border: Border.all(color: Colors.black12),
                       ),
                       child: Row(
                         children: [
                           Expanded(child: Text(track.title, style: const TextStyle(fontSize: 13))),
                           if (isDownloading)
                             const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                           else ...[
                             // Sample Button
                             if (!isDownloaded)
                               IconButton(
                                 icon: Icon(Icons.hourglass_empty, size: 20, color: isSample ? Colors.green : Colors.grey),
                                 tooltip: "Download Sample",
                                 onPressed: isSample ? null : () => state.downloadTrack(track.id, isSample: true),
                               ),
                             // Full Button
                             IconButton(
                               icon: Icon(isDownloaded ? Icons.check_circle : Icons.download, 
                                 size: 20, 
                                 color: isDownloaded ? Colors.green : theme.primaryColor
                               ),
                               onPressed: isDownloaded ? null : () => state.downloadTrack(track.id),
                             ),
                           ]
                         ],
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
  
  Widget _buildDownloadAction(BuildContext context, String label, IconData icon, {bool isDestructive = false, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDestructive ? Colors.red.withOpacity(0.1) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDestructive ? Colors.red.withOpacity(0.3) : Colors.black12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: isDestructive ? Colors.red : Theme.of(context).primaryColor),
            const SizedBox(width: 8),
            Text(
              label, 
              style: TextStyle(
                color: isDestructive ? Colors.red : Theme.of(context).primaryColor,
                fontWeight: FontWeight.w600
              )
            ),
          ],
        ),
      ),
    );
  }
}
