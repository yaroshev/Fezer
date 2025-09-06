# UI/UX Design Specification

This document outlines the visual design, user experience, and interface components for the Tool Tracking App.

## Design Principles

1. **Simplicity**: Clean, uncluttered interfaces with a focus on the task at hand
2. **Efficiency**: Minimize taps and interactions to complete common tasks
3. **Clarity**: Clear visual hierarchy, readable typography, and intuitive controls
4. **Consistency**: Maintain consistent patterns and behaviors throughout the app
5. **Accessibility**: Support for all users, including those with disabilities

## Color Palette

### Primary Colors
- **Primary Blue**: #0055FF
  - Dark Mode: #3385FF
- **Secondary Blue**: #003399
  - Dark Mode: #4D88FF

### Secondary Colors
- **Accent Orange**: #FF6600
  - Dark Mode: #FF8533
- **Accent Green**: #00CC66
  - Dark Mode: #33FF99

### Neutral Colors
- **Background Light**: #F5F5F7
  - Dark Mode: #1C1C1E
- **Card Background Light**: #FFFFFF
  - Dark Mode: #2C2C2E
- **Text Primary Light**: #000000
  - Dark Mode: #FFFFFF
- **Text Secondary Light**: #6E6E73
  - Dark Mode: #A1A1A6
- **Divider Light**: #E5E5EA
  - Dark Mode: #38383A

### Functional Colors
- **Success**: #34C759
  - Dark Mode: #30D158
- **Warning**: #FF9500
  - Dark Mode: #FFD60A
- **Error**: #FF3B30
  - Dark Mode: #FF453A
- **Information**: #0084FF
  - Dark Mode: #0A84FF

## Typography

### Font Family
- System font (San Francisco on iOS)

### Font Sizes
- **Large Title**: 34pt
- **Title 1**: 28pt
- **Title 2**: 22pt
- **Title 3**: 20pt
- **Headline**: 17pt (Semi-bold)
- **Body**: 17pt
- **Callout**: 16pt
- **Subhead**: 15pt
- **Footnote**: 13pt
- **Caption 1**: 12pt
- **Caption 2**: 11pt

### Font Weights
- **Regular**: For most body text
- **Medium**: For emphasis and interactive elements
- **Semibold**: For headlines and important information
- **Bold**: For titles and critical information

## Iconography

- Use SF Symbols for built-in icons to ensure consistency with iOS
- Custom icons should follow the same visual style as SF Symbols
- Icon sizes:
  - **Tab Bar Icons**: 25x25 pt
  - **Navigation Bar Icons**: 22x22 pt
  - **List Item Icons**: 20x20 pt
  - **Small Indicators**: 16x16 pt

## Common UI Components

### Buttons

#### Primary Button
- Height: 50pt
- Corner Radius: 10pt
- Background: Primary Blue
- Text: White, 17pt, Medium
- States: Normal, Pressed, Disabled

#### Secondary Button
- Height: 50pt
- Corner Radius: 10pt
- Border: 1pt, Primary Blue
- Background: Transparent
- Text: Primary Blue, 17pt, Medium
- States: Normal, Pressed, Disabled

#### Text Button
- Height: 44pt
- Background: Transparent
- Text: Primary Blue, 17pt, Regular
- States: Normal, Pressed, Disabled

### Cards

#### Standard Card
- Background: Card Background
- Corner Radius: 12pt
- Shadow: 0 2pt 8pt rgba(0,0,0,0.1)
- Padding: 16pt

#### Tool Card
- Background: Card Background
- Corner Radius: 12pt
- Shadow: 0 2pt 8pt rgba(0,0,0,0.1)
- Tool Image: 60x60 pt
- Title: Headline, 17pt, Semibold
- Subtitle: Subhead, 15pt, Regular
- Status Indicator: 8pt circle with status color

### Form Elements

#### Text Field
- Height: 50pt
- Background: Card Background
- Border: 1pt, Divider
- Corner Radius: 8pt
- Padding: 0 16pt
- Text: Body, 17pt
- Label: Subhead, 15pt

#### Segmented Control
- Height: 32pt
- Background: Card Background
- Selected Segment: Primary Blue
- Text: Subhead, 15pt

#### Toggle
- Use standard iOS toggle
- Tint: Primary Blue

### Navigation

#### Tab Bar
- Background: Card Background
- Active Icon: Primary Blue
- Inactive Icon: Text Secondary
- Text: Caption 1, 11pt

#### Navigation Bar
- Background: Card Background
- Title: Headline, 17pt, Semibold
- Icons: 22x22 pt

#### List View
- Row Height: 60pt
- Separator: Divider
- Title: Body, 17pt
- Subtitle: Subhead, 15pt
- Accessory: Chevron, 12x12 pt

## Screen-Specific Designs

### Login Screen
- Full-screen background with subtle pattern
- App logo centered at top third
- PIN pad with large numeric buttons
- Forgot PIN link below keypad
- Biometric authentication option if available

### Dashboard
- Status summary at top (card with key metrics)
- Quick action buttons below status card
- Recent activity list
- Tab bar for main navigation

### Tool Inventory
- Search bar at top
- Filter/sort controls below search
- Grid/list toggle
- Tool cards in either grid or list view
- Status indicators on each card
- Scan FAB in bottom right

### Tool Detail
- Hero image of tool
- Basic info card (name, serial number, status)
- QR code display with option to share
- Check-out/Check-in button based on status
- History tab showing previous usage
- Specifications tab with detailed info

### Check-Out Flow
- Tool info at top
- User confirmation (if needed)
- Expected return date/time picker
- Job site selector
- Notes field
- Large "Confirm Check-out" button at bottom

### Check-In Flow
- Tool info at top
- Condition selector (with visual indicators)
- Optional issue reporting
- Notes field
- Large "Confirm Return" button at bottom

### Admin - Register Tool
- Image upload/capture area at top
- Form fields for tool details
- Serial number scan option
- QR code preview
- Save/Generate QR button at bottom

## Animations and Transitions

### Page Transitions
- Standard iOS push/pop for navigation stack
- Cross-fade for tab changes
- Modal slide up for action sheets and forms

### Interactive Elements
- Button press: Scale down slightly (0.97)
- Toggle: Standard iOS animation
- List selection: Background highlight fade
- Card press: Light scale and shadow increase

### Loading States
- Skeleton screens for data loading
- Activity indicators for actions
- Success animations for completed tasks

## Responsive Design

- Support for iPhone 13 Pro Max as primary target
- Adaptable layouts for other screen sizes
- Support for both portrait and landscape orientations
- Dynamic Type support for accessibility

## Accessibility

- Proper VoiceOver support with meaningful labels
- Sufficient color contrast (WCAG AA compliance)
- Support for Dynamic Type
- Haptic feedback for important actions
- Large touch targets (minimum 44x44 pt)

## Dark Mode

- Complete support for Dark Mode
- Custom color assets that adapt automatically
- Testing in both light and dark environments
- No harsh contrasts in dark mode

## Empty States and Error Handling

### Empty States
- Illustrated empty state for lists without data
- Helpful text explaining how to add items
- Action button to begin adding items

### Error States
- Non-intrusive error messages
- Clear explanation of the issue
- Suggested action to resolve the problem
- Option to retry or contact support

## User Flows

### Tool Check-Out Flow
1. User opens app → Dashboard
2. Taps "Check-out Tool" or scans QR code
3. Reviews tool information
4. Sets expected return date
5. Confirms check-out
6. Receives success confirmation

### Tool Check-In Flow
1. User opens app → Dashboard
2. Taps "Check-in Tool" or views active check-outs
3. Selects tool to return
4. Reports condition and any issues
5. Confirms return
6. Receives success confirmation

### Tool Registration Flow (Admin)
1. Admin opens app → Admin section
2. Taps "Register New Tool"
3. Captures or uploads image
4. Enters tool details
5. Generates QR code
6. Saves and optionally prints QR code

## UI Component Library

To ensure consistency and reusability, we'll create a component library with the following elements:

1. **FezerButton**: Customizable button with various styles
2. **FezerCard**: Card container with consistent styling
3. **FezerToolCard**: Specialized card for tool display
4. **FezerTextField**: Text input field with consistent styling
5. **FezerStatusBadge**: Visual indicator for tool/checkout status
6. **FezerQRCodeView**: QR code display with options to share/print
7. **FezerEmptyStateView**: Consistent empty state display
8. **FezerLoadingIndicator**: Activity indicators with consistent styling

Each component will support both light and dark mode, accessibility features, and consistent behavior across the app. 