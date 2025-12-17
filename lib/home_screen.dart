import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'state.dart';
import 'models.dart';
import 'components/audio_tile.dart';
import 'components/settings_drawer.dart';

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
          "Background Noise", 
          style: TextStyle(
            color: Theme.of(context).textTheme.bodyMedium?.color,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          )
        ),
        actions: [
          // Stop All Button (only if something is playing)
          // Ideally check if players.isNotEmpty, but sticking to UI consistency
          IconButton(
            icon: const Icon(Icons.stop_circle_outlined),
            tooltip: "Stop All",
            onPressed: () => state.stopAll(),
          ),
          
          // Edit Mode Toggle
          IconButton(
            icon: Icon(
              state.editMode ? Icons.check : Icons.edit,
              color: state.editMode ? Theme.of(context).primaryColor : null
            ),
            tooltip: state.editMode ? "Done" : "Edit Tiles",
            onPressed: () => state.toggleEditMode(),
          ),
          
          if (state.editMode)
             IconButton(
               icon: const Icon(Icons.add),
               tooltip: "Add Custom Track",
               onPressed: () => state.addCustomTrack(),
             ),
          
          // Log Toggle
          IconButton(
            icon: Icon(Icons.terminal, color: state.showDebugLogs ? Theme.of(context).primaryColor : null),
            tooltip: "Debug Logs",
            onPressed: () => state.toggleDebugLogs(),
          ),

          // Settings (opens drawer)
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.settings),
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
          
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: 1.1,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
            ),
            itemCount: state.visibleTracks.length,
            itemBuilder: (context, index) {
              final track = state.visibleTracks[index];
              
              // Handle "hidden" logic if we want to respect hidden tiles
              // State doesn't expose list filtered by hidden yet, let's just do it here if possible
              // But GridView builder index matching is tricky if we filter on the fly without a separate list.
              // For now, let's assume we show all, or if strictly parity, we need a filtered list in State.
              // Let's defer "hiding" being persistent visual removal for this GridView. 
              // Instead, we might just dim them or show them if "Edit Mode" is on.
              
              return AudioTile(track: track);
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
