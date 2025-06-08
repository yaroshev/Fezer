# Tool Tracking App (MFC)

A mobile application for tracking tools and equipment in a work environment, allowing workers to check out/in tools, and administrators to manage the tool inventory.

## Architecture

This project follows the MVVM (Model-View-ViewModel) architecture pattern to ensure clean separation of concerns:

- **Models**: Core data entities representing the domain objects (Tools, Users, CheckoutRecords, etc.)
- **Views**: SwiftUI views that represent the UI
- **ViewModels**: Intermediary between Models and Views, containing business logic and state
- **Services**: Handles external dependencies like Firebase, authentication, and CoreData

## Tech Stack

- **Language**: Swift
- **UI Framework**: SwiftUI
- **Local Storage**: CoreData
- **Remote Backend**: Firebase
- **Authentication**: Firebase Auth
- **QR Code**: Built-in QR code generation and scanning

## File Structure

```
MFC/
├── App/
│   └── MFCApp.swift
├── Features/
│   ├── Authentication/
│   │   ├── Models/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── Dashboard/
│   │   ├── Models/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── ToolInventory/
│   │   ├── Models/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── CheckoutSystem/
│   │   ├── Models/
│   │   ├── Views/
│   │   └── ViewModels/
│   └── Admin/
│       ├── Models/
│       ├── Views/
│       └── ViewModels/
├── Core/
│   ├── Data/
│   │   ├── CoreData/
│   │   └── Repositories/
│   ├── Services/
│   │   ├── FirebaseService.swift
│   │   ├── AuthService.swift
│   │   └── QRCodeService.swift
│   └── Utils/
│       ├── Extensions/
│       └── Helpers/
├── Resources/
│   ├── Assets.xcassets/
│   ├── CoreData.xcdatamodeld/
│   └── GoogleService-Info.plist
└── Preview Content/
```

## Implementation Phases

### Phase 1: Foundation & Authentication
- Project setup with MVVM architecture
- Firebase integration
- CoreData model design
- Authentication system (PIN-based login)
- Basic UI components and theme setup

### Phase 2: Tool Inventory Management
- Tool model implementation
- Tool listing and filtering
- QR code generation for tools
- Tool registration for admins
- Basic CRUD operations for tools

### Phase 3: Check-out/Check-in System
- Check-out workflow implementation
- Check-in workflow implementation
- Tool history logging
- User session tracking
- Status updates and notifications

### Phase 4: Admin Features & Dashboard
- Admin panel for user management
- Dashboard with tool status overview
- Reports and statistics
- Time tracking implementation
- Export functionality

### Phase 5: Polish & Optimization
- UI/UX refinements
- Performance optimizations
- Error handling improvements
- Unit and UI testing
- Documentation

## Testing Strategy
- Each feature should have corresponding unit tests
- UI tests for critical user flows
- Mock services for isolated testing

## Notes for AI Agents

1. **Context Window Management**:
   - Keep files under 500 lines
   - Split complex components into smaller, reusable parts
   - Use clear naming conventions for easy file identification

2. **Firebase Integration**:
   - All Firebase calls should be abstracted in service classes
   - Don't expose Firebase-specific types in ViewModels

3. **CoreData Best Practices**:
   - Use NSPersistentContainer for managing the Core Data stack
   - Create a DataManager service to abstract CoreData operations
   - Implement proper error handling for CoreData operations

4. **SwiftUI Guidelines**:
   - Use ViewBuilders for complex view composition
   - Maintain a clear separation between view and business logic
   - Use environment objects for dependency injection

5. **Documentation**:
   - Document all public interfaces with proper comments
   - Update README.md as new features are implemented

6. **Environment**:
   - Target iOS 15+ (optimized for iPhone 13 Pro Max)
   - Support both light and dark mode 