import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_reorderable_grid_view/widgets/reorderable_builder.dart';
import 'state.dart';
import 'components/audio_tile.dart';
import 'components/settings_drawer.dart';
import 'components/favorites_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // Show loading screen while initializing
    if (!state.isInitialized) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(height: 24),
              Text(
                'Loading...',
                style: TextStyle(
                  fontSize: 16,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).canvasColor,
        elevation: 0,
        title: Text(
          "Onkei (音景)",
          style: TextStyle(
            color: Theme.of(context).textTheme.bodyMedium?.color,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          )
        ),
        actions: [
          // Play / Stop Toggle Button
          Builder(
            builder: (ctx) => IconButton(
              icon: Icon(
                state.hasPlayingTracks
                    ? Icons.stop_circle_outlined
                    : Icons.playlist_play,
              ),
              tooltip: state.hasPlayingTracks
                  ? "Stop All"
                  : (state.hasStoppedTracks ? "Resume" : "Play Last Set"),
              color: Colors.grey[800],
              onPressed: state.hasPlayingTracks
                  ? () {
                      // Just stop - don't do anything else
                      state.stopAll();
                    }
                  : (state.hasStoppedTracks
                      ? () {
                          // Resume the tracks that were just stopped
                          state.resumeStoppedTracks();
                        }
                      : (state.hasLastSession
                          ? () {
                              state.playLastSession();
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Restoring ${state.lastSession!.playingTrackIds.length} tracks',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          : null)),
            ),
          ),

          // Edit Mode Toggle
          IconButton(
            icon: Icon(
              state.editMode ? Icons.check : Icons.edit,
            ),
            tooltip: state.editMode ? "Done" : "Edit Tiles",
            color: Colors.grey[800],
            onPressed: () => state.toggleEditMode(),
          ),

          if (state.editMode)
             IconButton(
               icon: const Icon(Icons.add),
               tooltip: "Add Custom Track",
               color: Colors.grey[800],
               onPressed: () => state.addCustomTrack(),
             ),

          // Favorites Button
          IconButton(
            icon: Icon(
              state.favorites.isEmpty ? Icons.favorite_border : Icons.favorite,
            ),
            tooltip: "Favorites",
            color: Colors.grey[800],
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (ctx) => const FavoritesSheet(),
              );
            },
          ),

          // Settings (opens drawer)
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.settings),
              color: Colors.grey[800],
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
      ),
      endDrawer: const SettingsDrawer(),
      body: Stack(
        children: [
        LayoutBuilder(
        builder: (context, constraints) {
          // Responsive grid
          int crossAxisCount = constraints.maxWidth > 600 ? 3 : 2;
          if (constraints.maxWidth > 900) crossAxisCount = 4;

          // Generate children
          final generatedChildren = state.visibleTracks.map((track) {
            return AudioTile(
              key: ValueKey(track.id),
              track: track,
            );
          }).toList();

          return ReorderableBuilder<AudioTile>(
            onReorder: (reorderedListFunction) {
              if (state.editMode) {
                // The reorderedListFunction takes the current list and returns the reordered list
                final reorderedChildren = reorderedListFunction(generatedChildren);

                // Map widgets back to track IDs to find what moved
                final originalIds = generatedChildren.map((child) => (child.key as ValueKey?)?.value as String).toList();
                final reorderedIds = reorderedChildren.map((child) => (child.key as ValueKey?)?.value as String).toList();

                // Find the first item that moved
                for (int newIndex = 0; newIndex < reorderedIds.length; newIndex++) {
                  final trackId = reorderedIds[newIndex];
                  final oldIndex = originalIds.indexOf(trackId);
                  if (oldIndex != newIndex) {
                    state.reorderTiles(oldIndex, newIndex);
                    break;
                  }
                }
              }
            },
            children: generatedChildren,
            builder: (children) {
              return GridView(
                padding: const EdgeInsets.all(16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  childAspectRatio: 1.1,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                ),
                children: children,
              );
            },
          );
        },
      ),
      
      // Floating Log Overlay
      if (state.showDebugLogs)
        Positioned(
          bottom: 20, 
          left: 20, 
          right: 20,
          child: IgnorePointer(
            ignoring: false, // Allow scrolling
            child: Container(
              height: 150,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Debug Log", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  const Divider(color: Colors.white24, height: 8),
                  Expanded(
                    child: ListView.builder(
                      reverse: true, // Auto-scroll to bottom (which is top in reverse list) - wait insert(0) is top
                      // actually logs are inserted at 0, so just normal list view is fine
                      itemCount: state.logs.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            state.logs[index], 
                            style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'Courier')
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        ],
      ),
    );
  }
}
