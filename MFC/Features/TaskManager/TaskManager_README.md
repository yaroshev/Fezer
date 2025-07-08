# Task Manager - Access-Point-Based MVVM Architecture

## Overview
The Task Manager has been reorganized using **MVVM pattern** with **access-point-based structure** for improved maintainability and clear separation of concerns.

## Architecture Pattern
- **Model**: Data structures and business logic
- **View**: UI components and presentation layer
- **ViewModel**: Binding layer between Model and View

## Organization Principle
Components are organized by **access points** - the different ways users interact with tasks in the application.

## Directory Structure

```
TaskManager/
├── AccessPoints/
│   ├── HomeAccess/           # Main dashboard/home screen access
│   │   ├── Views/
│   │   │   ├── TaskWidget.swift                    # Widget component ONLY
│   │   │   ├── TasksOverviewSheet.swift           # Tasks overview ONLY
│   │   │   ├── TaskDetailSheet.swift              # Task details ONLY
│   │   │   ├── CreateTaskSheet.swift              # Task creation ONLY
│   │   │   ├── CompleteTaskSheet.swift            # Task completion ONLY
│   │   │   └── FlagIssueSheet.swift               # Issue flagging ONLY
│   │   └── ViewModels/
│   │       ├── TaskWidgetViewModel.swift          # Widget business logic
│   │       ├── TasksOverviewViewModel.swift       # Overview business logic
│   │       ├── TaskDetailViewModel.swift          # Detail business logic
│   │       └── CreateTaskViewModel.swift          # Creation business logic
│   │
│   └── ProjectAccess/        # Project-specific screens and functionality
│       ├── Views/
│       │   ├── TaskListView.swift                 # Project task lists
│       │   └── TaskFiltersSheet.swift             # Task filtering
│       └── ViewModels/
│           └── ProjectTasksViewModel.swift        # Project task logic
│
└── Shared/                   # Shared components across access points
    ├── Models/               
    │   └── TaskModels.swift                       # Data models
    └── Services/
        ├── TaskService.swift                      # Core task operations
        └── TaskManagerService.swift               # Shared business logic
```

## Component Separation

### File Organization Requirements
- **Each file contains ONLY code for its specific component**
- **No mixed responsibilities within files**
- **Clear component marking and labeling**

### Home Access Components
| Component | Purpose | Content |
|-----------|---------|---------|
| `TaskWidget.swift` | Dashboard widget | Widget display logic ONLY |
| `TasksOverviewSheet.swift` | Tasks overview | Overview display ONLY |
| `TaskDetailSheet.swift` | Task details | Detail view ONLY |
| `CreateTaskSheet.swift` | Task creation | Creation form ONLY |

### Project Access Components
| Component | Purpose | Content |
|-----------|---------|---------|
| `TaskListView.swift` | Project task lists | List display ONLY |
| `TaskFiltersSheet.swift` | Task filtering | Filter UI ONLY |

## MVVM Implementation

### ViewModels
- Each View has a dedicated ViewModel
- ViewModels handle business logic and data binding
- No UI code in ViewModels
- Proper dependency injection

### Models
- Pure data structures
- Shared across all access points
- Located in `Shared/Models/`

### Services
- Core business operations
- Shared across ViewModels
- Located in `Shared/Services/`

## Usage Examples

### Using TaskWidget (Home Access)
```swift
import SwiftUI

struct HomeView: View {
    var body: some View {
        TaskWidget(onTaskWidgetTap: {
            // Handle widget tap
        })
    }
}
```

### Using ProjectTasksViewModel (Project Access)
```swift
import SwiftUI

struct ProjectDetailView: View {
    @StateObject private var taskViewModel = ProjectTasksViewModel()
    let projectId: UUID
    
    var body: some View {
        // Project-specific task management
        TaskListView()
            .onAppear {
                Task {
                    await taskViewModel.loadProjectTasks(projectId: projectId)
                }
            }
    }
}
```

## Benefits

1. **Clear Separation**: Each component has a single responsibility
2. **Access-Point Organization**: Code is organized by how users access it
3. **MVVM Pattern**: Clean separation between data, business logic, and UI
4. **Maintainability**: Easy to find and modify specific functionality
5. **Testability**: ViewModels can be tested independently
6. **Scalability**: Easy to add new access points or components

## File Naming Convention

- **Views**: `[Component][Type].swift` (e.g., `TaskWidget.swift`, `TaskDetailSheet.swift`)
- **ViewModels**: `[Component]ViewModel.swift` (e.g., `TaskWidgetViewModel.swift`)
- **Services**: `[Purpose]Service.swift` (e.g., `TaskService.swift`)
- **Models**: `[Domain]Models.swift` (e.g., `TaskModels.swift`)

## Migration from Old Structure

The previous structure has been reorganized as follows:

| Old Location | New Location | Reason |
|-------------|--------------|---------|
| `Views/TaskManagementWidget.swift` | `HomeAccess/Views/TaskWidget.swift` | Widget functionality |
| `Views/TasksOverviewSheet.swift` | `HomeAccess/Views/TasksOverviewSheet.swift` | Overview functionality |
| `Views/TaskDetailView.swift` | `HomeAccess/Views/TaskDetailSheet.swift` | Detail functionality |
| `Views/CreateTaskSheet.swift` | `HomeAccess/Views/CreateTaskSheet.swift` | Creation functionality |
| `Views/TaskListView.swift` | `ProjectAccess/Views/TaskListView.swift` | Project-specific |
| `ViewModels/TaskManager.swift` | `Shared/Services/TaskManagerService.swift` | Shared service | 