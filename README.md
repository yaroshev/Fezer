# Fezer (Madness Field Construction) - Workforce Management System

A comprehensive workforce management system designed for construction and field work companies, featuring project management, time tracking, tools/supplies management, and team coordination across multiple platforms.

## 🏗️ Project Overview

Fezer is a multi-platform workforce management system that enables construction companies to efficiently manage their projects, teams, tools, and time tracking. The system consists of a native iOS app, React Native components, web-based email flows, and a Supabase backend.

## 🚀 Key Features

### 📱 Core Mobile App Features
- **User Management**: Admin, Client, and Employee role-based access
- **Project Management**: Blueprint viewing, project phases, team assignments
- **Time Tracking**: Clock in/out with project switching and session management
- **Tools & Supplies Management**: QR code scanning, checkout/checkin, inventory tracking
- **Team Management**: Team creation, member assignments, communication
- **Task Management**: Task creation, assignment, and progress tracking
- **Availability Management**: Schedule management and availability tracking
- **Progress Reports**: Project reporting and documentation
- **Home Dashboard**: Widget-based overview with quick actions

### 🔧 Technical Features
- **Multi-Platform**: iOS (SwiftUI), React Native, Web
- **Real-time Updates**: Live data synchronization across devices
- **Offline Support**: Core functionality works without internet
- **QR Code Integration**: Tool/supply scanning and management
- **Email Workflows**: Automated user onboarding and notifications
- **Role-Based Access**: Different interfaces for admins, clients, and employees

## 🏗️ Architecture

### MVVM Pattern
The project follows Model-View-ViewModel architecture:
- **Models**: Core data entities (User, Project, Tool, Team, etc.)
- **Views**: SwiftUI views for UI presentation
- **ViewModels**: Business logic and state management
- **Services**: External integrations and data operations

### Tech Stack
- **iOS**: SwiftUI, Swift 5.5+, iOS 15+
- **Cross-Platform**: React Native, TypeScript
- **Backend**: Supabase (PostgreSQL, Auth, Storage)
- **Email Frontend**: HTML/CSS/JavaScript with Netlify deployment
- **Authentication**: Supabase Auth with email confirmation
- **Storage**: Supabase Storage for images and documents

## 📁 Project Structure

```
Fezer/
├── Fezer/                              # iOS SwiftUI App
│   ├── App/                          # App entry point
│   │   └── FezerApp.swift
│   ├── Features/                     # Feature modules
│   │   ├── Login/                    # Authentication system
│   │   ├── MyProjects/               # Project management
│   │   │   ├── ProjectDetailsView/   # New modular project details
│   │   │   │   ├── Modes/           # Align, Clear, Markup, Pages modes
│   │   │   │   ├── Viewfinder/      # Blueprint viewing system
│   │   │   │   └── Cache/           # Project asset caching
│   │   │   └── OldProjectDetailsView/ # Legacy components
│   │   ├── ClockInOut/              # Time tracking
│   │   ├── ToolsManager/            # Tools management
│   │   ├── SuppliesManager/         # Supplies management
│   │   ├── MyTeams/                 # Team management
│   │   ├── TaskManager/             # Task management
│   │   ├── MyAvailability/          # Availability management
│   │   ├── ProgressReports/         # Progress reporting
│   │   ├── HomeWidgets/             # Dashboard widgets
│   │   └── Admin/                   # Admin features
│   ├── Core/                        # Core utilities
│   │   ├── Models/                  # Data models
│   │   ├── Services/                # Service layer
│   │   └── Extensions/              # Swift extensions
│   └── UI/                          # Shared UI components
│       ├── Views/                   # Main app views
│       └── Components/              # Reusable components
├── src/                             # React Native Components
│   ├── screens/                     # RN screens
│   └── navigation/                  # Navigation setup
├── email-frontend/                  # Web-based email flows
│   ├── index.html                   # Password setup flow
│   └── deploy.sh                    # Netlify deployment
├── supabase/                        # Backend configuration
│   ├── functions/                   # Edge functions
│   ├── migrations/                  # Database schema
│   └── templates/                   # Email templates
├── FezerTests/                        # iOS unit tests
└── FezerUITests/                      # iOS UI tests
```

## 👥 User Roles

### 🔧 Employee
- Clock in/out with location tracking
- View assigned projects and tasks
- Check out/in tools and supplies
- Submit progress reports
- Manage personal availability

### 👔 Admin
- Full system access and management
- User approval and management
- Project creation and assignment
- Inventory management
- Team management
- System configuration

### 🏢 Client
- View project progress and reports
- Access project documentation
- Review team performance
- Approve project milestones

## 🎯 Core Workflows

### 1. User Onboarding
1. User requests access through mobile app
2. Admin reviews and approves request
3. User receives email confirmation
4. User sets up password via web interface
5. User logs into mobile app

### 2. Project Management
1. Admin creates project with blueprints
2. Teams are assigned to projects
3. Tasks are created and assigned
4. Employees track time against projects
5. Progress is reported and reviewed

### 3. Tools & Supplies Management
1. Admin creates tools/supplies with QR codes
2. Employees scan QR codes to check out items
3. System tracks location and usage
4. Employees return items when done
5. Admin monitors inventory levels

### 4. Time Tracking
1. Employee clocks in at job site
2. Camera captures location/timestamp
3. Employee selects active project
4. System tracks time automatically
5. Employee clocks out with summary

## 🔄 Data Flow

### Authentication
```
Mobile App → Supabase Auth → JWT Token → API Access
```

### Real-time Updates
```
User Action → Supabase → Real-time Subscription → UI Update
```

### Email Workflow
```
Admin Action → Supabase Function → Email Template → User Email → Web Frontend
```

## 📧 Email Integration

### Supabase Edge Functions
- **email-confirm**: Handles email verification
- **send-email**: Sends notification emails
- **setup-password**: Secure password setup

### Email Templates
- Welcome emails for new users
- Password reset notifications
- Project assignment alerts
- System notifications

## 🔧 Development Setup

### Prerequisites
- Xcode 15+ (for iOS development)
- Node.js 18+ (for React Native and functions)
- Supabase CLI (for backend development)

### iOS Development
```bash
# Open the iOS project
open Fezer.xcodeproj

# Configure Supabase credentials
# Update SupabaseService.swift with your credentials
```

### React Native Development
```bash
# Install dependencies
npm install

# Run on iOS
npx react-native run-ios

# Run on Android
npx react-native run-android
```

### Backend Development
```bash
# Start Supabase locally
supabase start

# Apply migrations
supabase db push

# Deploy functions
supabase functions deploy
```

### Email Frontend
```bash
# Navigate to email frontend
cd email-frontend

# Deploy to Netlify
./deploy.sh
```

## 🎨 Design System

### Color Palette
- **Primary**: Blue (#0055FF)
- **Secondary**: Orange (#FF6600) 
- **Success**: Green (#34C759)
- **Warning**: Yellow (#FF9500)
- **Error**: Red (#FF3B30)

### Typography
- **System Font**: San Francisco (iOS)
- **Custom Font**: aAsianNinja (branding)
- **Sizes**: Large Title (34pt) → Caption (11pt)

### UI Components
- Consistent button styles and spacing
- Apple Human Interface Guidelines compliance
- Dark mode support throughout
- Accessibility features included

## 📱 Platform Support

### iOS (Primary Platform)
- **Target**: iOS 15.0+
- **Devices**: iPhone (optimized for iPhone 13 Pro Max)
- **Features**: Full feature set with native performance

### React Native (Cross-Platform)
- **Target**: iOS 12+, Android 8+
- **Features**: Core functionality subset
- **Purpose**: Broader platform reach

### Web (Email Flows)
- **Target**: All modern browsers
- **Features**: User onboarding and password setup
- **Hosting**: Netlify with automatic deployment

## 🔒 Security Features

- **JWT Authentication**: Secure token-based auth
- **Role-Based Access**: Granular permission system
- **Email Verification**: Required for account activation
- **Password Requirements**: Strong password enforcement
- **Session Management**: Secure session handling
- **Data Encryption**: At-rest and in-transit encryption

## 📊 Database Schema

### Core Tables
- **users**: User profiles and authentication
- **projects**: Project information and metadata
- **teams**: Team organization and memberships
- **tools**: Tool inventory and tracking
- **supplies**: Supply inventory and usage
- **time_entries**: Clock in/out records
- **tasks**: Task management and assignments
- **availability**: User availability schedules

### Key Relationships
- Users belong to teams
- Teams are assigned to projects
- Tools/supplies are checked out to users
- Time entries are linked to projects
- Tasks are assigned to users and projects

## 🚀 Deployment

### iOS App Store
- Archive and upload through Xcode
- TestFlight for beta testing
- App Store Connect for distribution

### React Native
- iOS: Archive and upload to App Store
- Android: Generate signed APK/AAB for Play Store

### Backend (Supabase)
- Production database hosted on Supabase
- Edge functions deployed automatically
- Environment variables for configuration

### Email Frontend (Netlify)
- Automatic deployment from Git
- Custom domain support
- SSL certificate included

## 📈 Analytics & Monitoring

- **Supabase Analytics**: Database performance and usage
- **Crash Reporting**: Integrated error tracking
- **User Analytics**: Feature usage and engagement
- **Performance Monitoring**: App performance metrics

## 🔮 Future Enhancements

- **iPad Support**: Optimized tablet interface
- **Apple Watch**: Quick actions and notifications
- **Offline Sync**: Enhanced offline capabilities
- **Advanced Reporting**: Custom analytics dashboard
- **Integration APIs**: Third-party system connections
- **Machine Learning**: Predictive analytics and insights

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Follow the existing code style and architecture
4. Write tests for new functionality
5. Submit a pull request with detailed description

## 📜 License

This project is proprietary software. All rights reserved.

## 📞 Support

For technical support or questions, please contact the development team.

---

**Built with ❤️ for construction teams everywhere** 