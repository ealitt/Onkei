# Flutter Project Guidelines

## Project Overview

Flutter application for a background noise player. This noise player consists of selectable tiles that corresponds to specific sound files or streamable audio sources. Multiple audio tiles can be selected to be played overlayed over eachother. Sounds are looped unless stopped. This audio player app is made for focus, sleep, meditation, and relaxation.

## Technology Stack

- **Flutter SDK**: 3.24+ (latest stable)
- **State Management**: Riverpod 3.0
- **Architecture**: MVVM (Model-View-ViewModel)
- **Navigation**: go_router
- **Backend/API**: REST API / Firebase
- **Local Storage**: shared_preferences (for settings/tokens)
- **Additional Storage**: Hive (if complex data storage needed)

## Project Structure

```
lib/
├── core/              # Core utilities, constants, theme, extensions
├── data/              # Repositories and services (Model layer)
│   ├── models/        # Domain models
│   ├── repositories/  # Repository classes
│   └── services/      # API services, platform services
├── ui/                # Views and ViewModels (organized by feature)
│   ├── home/
│   │   ├── home_screen.dart
│   │   └── home_viewmodel.dart
│   ├── settings/
│   │   ├── settings_screen.dart
│   │   └── settings_viewmodel.dart
│   └── core/          # Shared widgets, theme
└── main.dart
```

## Development Commands

```bash
# Setup
flutter pub get
flutter pub upgrade

# Code generation (if using freezed, json_serializable, or riverpod_generator)
dart run build_runner build --delete-conflicting-outputs
dart run build_runner watch --delete-conflicting-outputs

# Testing
flutter test                          # Run all tests
flutter test test/unit/              # Unit tests only
flutter test test/widget/            # Widget tests only

# Code quality
flutter analyze
dart format lib/
dart fix --apply

# Build
flutter build apk --release          # Android
flutter build ios --release          # iOS
```

## Coding Conventions

### Widget Best Practices

- Use `StatelessWidget` for UI without internal state
- Use `ConsumerWidget` (from Riverpod) for widgets that watch providers
- Use `ConsumerStatefulWidget` only when you need both state and lifecycle methods
- Prefer `const` constructors for immutable widgets
- Use `ListView.builder` for long lists, never `ListView` with children array
- Extract complex widgets to separate files, not methods

### Styling

- Use `Theme.of(context)` for colors, never hardcoded values
- Define text styles in theme, reference with `Theme.of(context).textTheme`
- Use responsive sizing with `MediaQuery.of(context).size`

### Riverpod Patterns

- Use `@riverpod` annotation with code generation for new providers
- ViewModels should be `AsyncNotifier` or `Notifier` classes
- Watch providers in widgets using `ref.watch()`
- Use `ref.read()` for one-time reads in callbacks
- Use `ref.listen()` to react to state changes (navigation, snackbars)

### Navigation with go_router

- Define all routes in a single `router.dart` file
- Use `context.go()` for replacing the route
- Use `context.push()` for adding to navigation stack
- Pass simple data via path parameters or query parameters
- Use `extra` parameter for complex objects (not serializable in URL)

### Data Layer

- All API calls go through repository classes
- Use models with `fromJson`/`toJson` methods
- Handle errors at the repository level
- Return `AsyncValue<T>` from repositories for automatic loading/error states

### Local Storage

- Use `shared_preferences` for:
  - User settings and preferences
  - Authentication tokens
  - Simple key-value data
- Use `flutter_secure_storage` for sensitive data like API keys
- Consider Hive only if you need to store complex objects or large datasets

## Testing Requirements

- **Unit tests required** for all business logic and repositories
- **Widget tests** for complex UI components and user flows
- **Provider tests** for all Riverpod providers and ViewModels
- Aim for >70% code coverage on business logic

## What We Care About

- **Performance first**: Optimize for 60fps, lazy load when possible
- **Accessibility**: Semantic labels, screen reader support
- **Clean architecture**: Separation of concerns, testable code
- **Developer experience**: Code should be self-documenting
- **Type safety**: Leverage Dart's type system

## What We DON'T Want

- Over-engineering simple features
- Rewriting working code without clear benefit
- Breaking changes without migration paths
- Mixing different state management patterns
- Direct widget-to-widget communication (use Riverpod providers)
- God classes or files over 300 lines
- Hardcoded strings (use localization even if single language initially)

## Common Patterns

### ViewModel Pattern (MVVM with Riverpod)

```dart
@riverpod
class HomeViewModel extends _$HomeViewModel {
  @override
  FutureOr<List<Item>> build() async {
    // Initialize state - load data
    return ref.watch(itemRepositoryProvider).fetchItems();
  }

  Future<void> addItem(Item item) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await ref.read(itemRepositoryProvider).addItem(item);
      return ref.read(itemRepositoryProvider).fetchItems();
    });
  }
}
```

### Repository Pattern

```dart
class ItemRepository {
  final ApiService _apiService;
  
  ItemRepository(this._apiService);
  
  Future<List<Item>> fetchItems() async {
    try {
      final response = await _apiService.getItems();
      return response.map((json) => Item.fromJson(json)).toList();
    } catch (e) {
      // Log error
      rethrow;
    }
  }
}
```

### Consumer Widget Pattern

```dart
class HomeScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(homeViewModelProvider);
  
    return Scaffold(
      body: itemsAsync.when(
        data: (items) => ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) => ItemTile(items[index]),
        ),
        loading: () => const CircularProgressIndicator(),
        error: (error, stack) => Text('Error: $error'),
      ),
    );
  }
}
```

### Navigation Pattern

```dart
// Define routes
final router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/details/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return DetailsScreen(id: id);
      },
    ),
  ],
);

// Navigate
context.go('/details/123');
context.push('/settings');
```

## Dependencies Management

- Check `pubspec.yaml` before adding new packages
- Prefer well-maintained packages with high pub.dev scores
- Avoid packages with unresolved critical issues
- Document why dependencies were chosen

## Git Workflow

- Feature branches from `main`
- Run tests before committing: `flutter test`
- Run analyzer before pushing: `flutter analyze`
- Meaningful commit messages following conventional commits
- Format code before committing: `dart format lib/`

## Performance Guidelines

- Use `const` constructors wherever possible
- Avoid rebuilding entire trees, use targeted Riverpod providers
- Profile with DevTools before optimizing
- Lazy load images with `CachedNetworkImage`
- Use `ListView.builder` instead of `ListView` with fixed children

## Documentation

- Complex business logic requires inline comments
- Public APIs need dartdoc comments with examples
- Update this CLAUDE.md as patterns evolve
- Document architectural decisions in separate ADR files if needed

## Before Making Changes

- Read existing code in the same feature/module
- Follow established patterns in the codebase
- Ask before introducing new architectural patterns
- Consider backwards compatibility
- Check if similar functionality already exists

## Resources

- See `@README.md` for project setup instructions
- See `@docs/architecture.md` for detailed architecture decisions
- Riverpod docs: https://riverpod.dev
- go_router docs: https://pub.dev/packages/go_router
- Flutter official architecture guide: https://docs.flutter.dev/app-architecture
