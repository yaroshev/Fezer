# Viewfinder Renderer System

A rock-solid, Apple-grade file rendering system for the MFC app's viewfinder component. This system provides consistent, reliable file preview capabilities with proper error handling, state management, and performance optimization.

## Architecture Overview

The viewfinder renderer system follows a clean, modular architecture with the following components:

### Core Components

1. **ViewfinderRenderer Protocol** - The base interface all renderers implement
2. **BaseRenderer** - Abstract base class providing common functionality
3. **RendererFactory** - Factory pattern for creating appropriate renderers
4. **Specific Renderers** - Specialized renderers for different file types
5. **ViewfinderViewController** - Main controller managing renderer lifecycle

### Renderer Hierarchy

```
ViewfinderRenderer (Protocol)
├── BaseRenderer (Abstract Base Class)
    ├── ImageRenderer
    ├── DocumentRenderer
    ├── Model3DRenderer
    └── FallbackRenderer
```

## Supported File Types

### Images
- **Formats**: PNG, JPEG, HEIC, TIFF, BMP, GIF
- **Features**: Progressive loading, memory optimization, downsampling
- **Fit Mode**: `coverHeight` for optimal viewing

### Documents
- **Formats**: PDF
- **Features**: Multi-page support, zoom controls, page navigation
- **Fit Mode**: `coverHeight` for document viewing

### 3D Models
- **Formats**: USDZ, SCN, DAE, OBJ
- **Features**: SceneKit rendering, camera controls, lighting setup
- **Fit Mode**: `contain` for 3D viewing

### Fallback
- **Purpose**: Handles unsupported file types
- **Features**: Informative error messages, file metadata display
- **Fit Mode**: `contain` for consistent layout

## Key Features

### 🎯 Consistency
- **Unified State Management**: All renderers use the same state system
- **Consistent Error Handling**: Standardized error messages and recovery
- **Uniform Loading States**: Consistent loading indicators across all renderers
- **Standardized UI**: Apple-grade error and loading interfaces

### 🚀 Performance
- **Memory Optimization**: Intelligent memory management for large files
- **Progressive Loading**: Background loading with UI updates
- **Downsampling**: Automatic image optimization for device capabilities
- **Resource Cleanup**: Proper cleanup to prevent memory leaks

### 🛡️ Reliability
- **Error Recovery**: Graceful handling of corrupted or unsupported files
- **Fallback Rendering**: Always provides a meaningful user experience
- **State Validation**: Proper state transitions and validation
- **Thread Safety**: Safe background processing with main queue updates

### 🎨 Apple-Grade UX
- **Native UI Components**: Uses system fonts, colors, and icons
- **Accessibility Support**: Proper accessibility traits and labels
- **Haptic Feedback**: Tactile feedback for user interactions
- **Smooth Animations**: Fluid transitions and loading states

## Usage

### Basic Implementation

```swift
// Create a project file
let file = ProjectFile(url: fileURL)

// Create view controller
let viewController = ViewfinderViewController(file: file)

// Present the view controller
present(viewController, animated: true)
```

### Advanced Usage

```swift
// Monitor renderer state
let viewController = ViewfinderViewController(file: file)

// Check current state
let state = viewController.currentRendererState
switch state {
case .idle:
    print("Renderer is idle")
case .loading:
    print("Renderer is loading")
case .loaded:
    print("Renderer loaded successfully")
case .error(let message):
    print("Renderer error: \(message)")
}

// Update file
let newFile = ProjectFile(url: newFileURL)
viewController.updateFile(newFile)

// Reset renderer
viewController.resetRenderer()
```

### Custom Renderer Implementation

```swift
class CustomRenderer: BaseRenderer {
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        
        // Validate file type
        guard isValidFileType(file) else {
            updateState(.error("Invalid file type"))
            completion(.error("Invalid file type"))
            return
        }
        
        // Perform rendering
        executeOnBackgroundQueue { [weak self] in
            // Background processing
            self?.executeOnMainQueue {
                // UI updates
                self?.updateState(.loaded)
                completion(.loaded)
            }
        }
    }
    
    override func cleanUp() {
        // Custom cleanup logic
        super.cleanUp()
    }
}
```

## State Management

### Renderer States

- **`.idle`** - Initial state, no rendering activity
- **`.loading`** - Currently loading/processing file
- **`.loaded`** - Successfully rendered and displayed
- **`.error(String)`** - Error occurred with descriptive message

### State Transitions

```
idle → loading → loaded
idle → loading → error
loaded → loading → loaded (file update)
error → loading → loaded (retry)
```

## Error Handling

### Built-in Error Types

- **File Access Errors**: Permission denied, file not found
- **Format Errors**: Unsupported file types, corrupted files
- **Network Errors**: Remote file loading failures
- **Memory Errors**: Large file processing failures

### Error Recovery

- **Automatic Fallback**: Unknown files show informative fallback UI
- **User-Friendly Messages**: Clear, actionable error descriptions
- **Retry Capability**: Users can retry failed operations
- **Graceful Degradation**: System continues to function despite errors

## Performance Considerations

### Memory Management

- **Image Downsampling**: Large images automatically downsampled
- **Progressive Loading**: Load metadata first, then content
- **Resource Cleanup**: Proper cleanup of heavy resources
- **Memory-Mapped Files**: Efficient loading for smaller files

### Background Processing

- **Queue Management**: Uses appropriate QoS levels
- **UI Updates**: All UI updates on main queue
- **Cancellation**: Proper task cancellation on cleanup
- **Thread Safety**: Safe concurrent access patterns

## Testing

### Unit Tests

The system includes comprehensive unit tests covering:

- Renderer factory functionality
- State management
- Error handling
- File type detection
- Memory management
- Thread safety

### Test Coverage

```bash
# Run tests
xcodebuild test -scheme MFC -destination 'platform=iOS Simulator,name=iPhone 15'
```

## Best Practices

### For Developers

1. **Always Use Factory**: Use `RendererFactory.createRenderer(for:)` instead of direct instantiation
2. **Handle State Changes**: Monitor renderer state for proper UI updates
3. **Clean Up Resources**: Always call `cleanUp()` when done with renderers
4. **Use Background Queues**: Perform heavy operations on background queues
5. **Update UI on Main Queue**: All UI updates must be on the main queue

### For UI/UX

1. **Show Loading States**: Always indicate when content is loading
2. **Provide Error Context**: Give users actionable error information
3. **Support Retry**: Allow users to retry failed operations
4. **Maintain Consistency**: Use consistent UI patterns across all renderers
5. **Respect User Preferences**: Honor system accessibility settings

## Troubleshooting

### Common Issues

**Renderer not loading content**
- Check file URL validity
- Verify file exists and is accessible
- Monitor renderer state for errors

**Memory issues with large files**
- Ensure proper cleanup is called
- Check for memory leaks in custom renderers
- Monitor memory usage during file processing

**UI not updating**
- Verify UI updates are on main queue
- Check renderer state transitions
- Ensure container view is properly configured

### Debug Logging

Enable debug logging by setting the `DEBUG` flag:

```swift
#if DEBUG
print("[Viewfinder] Debug information")
#endif
```

## Future Enhancements

### Planned Features

- **Video Support**: Native video playback capabilities
- **Audio Support**: Audio file preview with waveform display
- **Document Editing**: Basic document annotation features
- **Cloud Integration**: Direct cloud storage file access
- **Collaboration**: Real-time collaborative viewing

### Performance Improvements

- **Caching Layer**: Intelligent file caching system
- **Preloading**: Predictive file preloading
- **Compression**: Advanced compression algorithms
- **Hardware Acceleration**: GPU-accelerated rendering

## Contributing

When contributing to the viewfinder system:

1. **Follow Architecture**: Maintain the established architecture patterns
2. **Add Tests**: Include unit tests for new functionality
3. **Update Documentation**: Keep documentation current
4. **Performance Testing**: Test with various file sizes and types
5. **Accessibility**: Ensure new features are accessible

## License

This viewfinder renderer system is part of the MFC app and follows the same licensing terms. 