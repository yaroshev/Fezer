# Home Widgets Feature

This feature provides widget-style components for the home view in both employee and admin views. The widgets are displayed in a 2x2 grid layout above the clock controls.

## Structure

```
HomeWidgets/
├── Views/
│   ├── ClockStatusWidget.swift      # Clock-in status and timer widget
│   ├── ToolsStatusWidget.swift      # Tools scanning status widget
│   └── HomeWidgetsContainer.swift   # Container for 2x2 grid layout
├── Models/
└── Services/
```

## Widgets

### 1. Clock Status Widget
- **Purpose**: Displays current clock-in status, timer, and project information
- **Features**:
  - Shows "Not Clocked In" state with tap-to-clock-in functionality
  - When clocked in, displays live timer and current project name
  - Visual status indicators (green dot for clocked in)
  - Tappable to initiate clock-in process when not clocked in

### 2. Tools Status Widget
- **Purpose**: Shows tool scanning status and inventory value
- **Features**:
  - "No Tools Scanned" state with tap-to-scan message
  - When tools are scanned, shows total inventory value and tool count
  - Responsibility indicator ("You are responsible")
  - Tappable to navigate to tools tab

### 3. Placeholder Widgets
- **Projects Widget**: Coming soon placeholder
- **Reports Widget**: Coming soon placeholder

## Integration

### Tab Navigation
The widgets integrate with the parent TabView through binding:
- `EmployeeView` passes `selectedTab` binding to `HomeView`
- `AdminView` passes `selectedTab` binding to `HomeView`
- `ClientView` passes `selectedTab` binding to `HomeView`
- Tools widget tap navigates to tab index 1 (Tools/Admin tab)

### Data Sources
- **Clock Status**: Uses existing `ClockInOutManager.shared`
- **Tools Status**: Uses `ToolsStatusManager` (currently with mock data)

## Usage

The widgets are automatically included in the `HomeView` for all user roles:

```swift
HomeWidgetsContainer(
    user: user,
    clockInOutManager: clockInOutManager,
    onToolsWidgetTap: {
        selectedTab = 1 // Navigate to tools tab
    }
)
```

## Future Enhancements

1. **Tools Integration**: Connect `ToolsStatusManager` to actual scanned tools data
2. **Projects Widget**: Implement active project information
3. **Reports Widget**: Add quick stats and reports access
4. **Real-time Updates**: Sync widget data with backend changes
5. **Customization**: Allow users to rearrange or hide widgets

## Notes

- Widgets maintain consistent styling with rounded corners and shadows
- Responsive design adapts to different screen sizes
- Accessibility support through proper labels and semantic structure
- Mock data is used for tools status until integration with tools feature is complete 